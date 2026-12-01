//! LAN WebSocket server: pushes the latest state JSON to every client, queues client commands,
//! and keeps each client's watch lists (watchStats, watchObjects) apart.

use serde_json::Value;
use std::collections::{BTreeSet, HashMap};
use std::io::ErrorKind;
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex, MutexGuard};
use std::thread;
use std::time::Duration;
use tungstenite::{Message, protocol::WebSocketConfig};

const MAX_CLIENTS: usize = 8;
const MAX_QUEUED: usize = 32;
const MAX_MESSAGE: usize = 4096;
const MAX_WATCHED: usize = 256; // apps watch ~140 object models (gold, money, plants)
const POLL: Duration = Duration::from_millis(100);

/// Watch commands handled here instead of being queued: (command, field holding the list).
pub const WATCH_STATS: &str = "watchStats";
pub const WATCH_OBJECTS: &str = "watchObjects";
const WATCH_KINDS: &[(&str, &str)] = &[(WATCH_STATS, "stats"), (WATCH_OBJECTS, "models")];

pub type Pairs = Vec<(String, String)>;

#[derive(Default)]
pub struct Server {
    state: Mutex<String>,
    commands: Mutex<Vec<Value>>,
    clients: AtomicUsize,
    next_id: AtomicU64,
    watches: Mutex<HashMap<(u64, &'static str), Pairs>>,
}

fn lock<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|e| e.into_inner())
}

impl Server {
    pub fn publish(&self, state: String) {
        *lock(&self.state) = state;
    }
    pub fn take_commands(&self) -> Vec<Value> {
        std::mem::take(&mut *lock(&self.commands))
    }
    /// Every connected client's list for one watch kind, merged, sorted and deduplicated.
    pub fn watched(&self, kind: &str) -> Pairs {
        let watches = lock(&self.watches);
        let all: BTreeSet<_> = watches.iter().filter(|((_, k), _)| *k == kind).flat_map(|(_, v)| v.iter().cloned()).collect();
        all.into_iter().collect()
    }
}

/// `[["A", "B"], ["C"]]` -> capped list of pairs; entries that aren't short strings are dropped.
fn parse_watch_list(list: &Value) -> Option<Pairs> {
    let name = |v: Option<&Value>| v.and_then(Value::as_str).filter(|s| s.len() <= 64).map(str::to_owned);
    Some(list.as_array()?
        .iter()
        .take(MAX_WATCHED)
        .filter_map(|s| Some((name(s.get(0))?, name(s.get(1)).unwrap_or_default())))
        .collect())
}

pub fn start(listener: TcpListener) -> Arc<Server> {
    let srv = Arc::new(Server::default());
    let s = srv.clone();
    thread::spawn(move || {
        for stream in listener.incoming().flatten() {
            if s.clients.load(Ordering::Relaxed) >= MAX_CLIENTS {
                continue; // dropping the stream closes it
            }
            let s = s.clone();
            s.clients.fetch_add(1, Ordering::Relaxed);
            thread::spawn(move || {
                let id = s.next_id.fetch_add(1, Ordering::Relaxed);
                let _ = serve(&s, stream, id);
                lock(&s.watches).retain(|(client, _), _| *client != id);
                s.clients.fetch_sub(1, Ordering::Relaxed);
            });
        }
    });
    srv
}

fn serve(srv: &Server, stream: TcpStream, id: u64) -> tungstenite::Result<()> {
    stream.set_nodelay(true)?;
    stream.set_read_timeout(Some(Duration::from_secs(5)))?; // a stalled handshake can't hold a slot
    let cfg = WebSocketConfig::default()
        .max_message_size(Some(MAX_MESSAGE))
        .max_frame_size(Some(MAX_MESSAGE));
    let Ok(mut ws) = tungstenite::accept_with_config(stream, Some(cfg)) else {
        return Ok(());
    };
    ws.get_ref().set_read_timeout(Some(POLL))?;
    let mut sent = String::new();
    loop {
        match ws.read() {
            Ok(Message::Text(t)) => {
                if let Ok(cmd) = serde_json::from_str::<Value>(&t) {
                    match WATCH_KINDS.iter().find(|(kind, _)| cmd["cmd"] == *kind) {
                        Some(&(kind, field)) => {
                            if let Some(list) = parse_watch_list(&cmd[field]) {
                                lock(&srv.watches).insert((id, kind), list);
                            }
                        }
                        None => {
                            let mut q = lock(&srv.commands);
                            if q.len() < MAX_QUEUED {
                                q.push(cmd);
                            }
                        }
                    }
                }
            }
            Ok(_) => {}
            Err(tungstenite::Error::Io(e)) if matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut) => {}
            Err(e) => return Err(e),
        }
        let state = lock(&srv.state).clone();
        if !state.is_empty() && state != sent {
            ws.send(Message::text(state.clone()))?;
            sent = state;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    use std::time::Instant;

    fn wait_until(mut ok: impl FnMut() -> bool) -> bool {
        let deadline = Instant::now() + Duration::from_secs(2);
        while Instant::now() < deadline {
            if ok() {
                return true;
            }
            thread::sleep(Duration::from_millis(20));
        }
        false
    }

    fn pairs(list: &[(&str, &str)]) -> Pairs {
        list.iter().map(|&(a, b)| (a.to_owned(), b.to_owned())).collect()
    }

    #[test]
    fn pushes_state_and_queues_commands() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let srv = start(listener);
        srv.publish(r#"{"type":"state","cash":100}"#.into());

        let (mut ws, _) = tungstenite::connect(format!("ws://{addr}")).unwrap();
        assert_eq!(ws.read().unwrap().to_text().unwrap(), r#"{"type":"state","cash":100}"#);

        ws.send(Message::text("not json")).unwrap();
        ws.send(Message::text(r#"{"cmd":"clearWaypoint"}"#)).unwrap();
        let mut got = Vec::new();
        wait_until(|| { got = srv.take_commands(); !got.is_empty() });
        assert_eq!(got, vec![json!({"cmd": "clearWaypoint"})]);

        srv.publish(r#"{"type":"state","cash":200}"#.into());
        assert_eq!(ws.read().unwrap().to_text().unwrap(), r#"{"type":"state","cash":200}"#);

        // Oversized messages close the connection instead of being buffered.
        ws.send(Message::text("x".repeat(MAX_MESSAGE + 1))).unwrap();
        let closed = (0..5).any(|_| ws.read().is_err());
        assert!(closed);
    }

    #[test]
    fn watch_lists_are_per_client_and_merged() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let srv = start(listener);
        let (mut a, _) = tungstenite::connect(format!("ws://{addr}")).unwrap();
        let (mut b, _) = tungstenite::connect(format!("ws://{addr}")).unwrap();

        a.send(Message::text(r#"{"cmd":"watchStats","stats":[["KILLS"],["DIST","MOUNT"]]}"#)).unwrap();
        b.send(Message::text(r#"{"cmd":"watchStats","stats":[["KILLS"],["DEATHS"]]}"#)).unwrap();
        b.send(Message::text(r#"{"cmd":"watchObjects","models":[["s_pickup_goldbar01x"]]}"#)).unwrap();
        let want = pairs(&[("DEATHS", ""), ("DIST", "MOUNT"), ("KILLS", "")]);
        assert!(wait_until(|| srv.watched(WATCH_STATS) == want), "{:?}", srv.watched(WATCH_STATS));
        assert!(wait_until(|| srv.watched(WATCH_OBJECTS) == pairs(&[("s_pickup_goldbar01x", "")])));
        assert!(srv.take_commands().is_empty(), "watch commands must not reach the script queue");

        // A client replacing its list, then leaving, only affects its own entries.
        a.send(Message::text(r#"{"cmd":"watchStats","stats":[]}"#)).unwrap();
        assert!(wait_until(|| srv.watched(WATCH_STATS) == pairs(&[("DEATHS", ""), ("KILLS", "")])));
        drop(b);
        assert!(wait_until(|| srv.watched(WATCH_STATS).is_empty() && srv.watched(WATCH_OBJECTS).is_empty()));
    }

    #[test]
    fn watch_list_validates_input() {
        let long = "X".repeat(65);
        let list = json!([["KILLS", "HORSE"], ["DEATHS"], [5], [long], "junk", ["A", 7]]);
        assert_eq!(parse_watch_list(&list).unwrap(), pairs(&[("KILLS", "HORSE"), ("DEATHS", ""), ("A", "")]));
        assert!(parse_watch_list(&json!("no")).is_none());
        let many: Vec<_> = (0..500).map(|n| json!([format!("S{n}")])).collect();
        assert_eq!(parse_watch_list(&json!(many)).unwrap().len(), MAX_WATCHED);
    }
}
