//! RDR2 companion plugin: reads player/horse/world state and serves it over a LAN WebSocket.

mod hook;
mod server;

use hook::{call, f, float, i, int, p, vec3, wait};
use serde_json::{Value, json};
use std::ffi::c_void;
use std::io::Write;
use std::sync::{Arc, OnceLock};

const ADDR: &str = "0.0.0.0:8765";
const TICK_MS: u32 = 200; // ~5 updates per second
const VERSION: &str = env!("CARGO_PKG_VERSION");
/// Raise only when a change would break existing clients (a field removed or its meaning changed).
const PROTOCOL: u32 = 1;

// Native hashes from alloc8or/rdr3-nativedb-data natives.json.
const PLAYER_ID: u64 = 0x217E9DC48139933D;
const PLAYER_PED_ID: u64 = 0x096275889B8E0EE0;
const DOES_ENTITY_EXIST: u64 = 0xD42BD6EB2E0F1677;
const IS_ENTITY_DEAD: u64 = 0x7D5B1F88E7504BBA;
const GET_ENTITY_COORDS: u64 = 0xA86D5F069399F44D;
const GET_ENTITY_HEADING: u64 = 0xC230DD956E2F5507;
const GET_ENTITY_HEALTH: u64 = 0x82368787EA73C0F7;
const GET_ENTITY_MAX_HEALTH: u64 = 0x15D757606D170C3C;
const GET_ATTRIBUTE_CORE_VALUE: u64 = 0x36731AC041289BB1;
const GET_PED_STAMINA: u64 = 0x775A1CA7893AA8B5;
const GET_PED_MAX_STAMINA: u64 = 0xCB42AFE2B613EE55;
const GET_PLAYER_DEAD_EYE: u64 = 0xA81D24AE0AF99A5E;
const GET_PLAYER_MAX_DEAD_EYE: u64 = 0x592F58BC4D2A2CF3;
const IS_PED_ON_MOUNT: u64 = 0x460BC76A0E10655E;
const GET_MOUNT: u64 = 0xE7E11B8DCBED1058;
const GET_SADDLE_HORSE_FOR_PLAYER: u64 = 0xB48050D326E9A2F3;
const GET_LAST_MOUNT: u64 = 0x4C8B59171957BCF7;
const MONEY_GET_CASH_BALANCE: u64 = 0x0C02DABFA3B98176;
const GET_CLOCK_HOURS: u64 = 0xC82CF208C2B19199;
const GET_CLOCK_MINUTES: u64 = 0x4E162231B823DBBF;
const GET_CLOCK_DAY_OF_WEEK: u64 = 0x4DD02D4C7FB30076;
const GET_CLOCK_DAY_OF_MONTH: u64 = 0xDF2FD796C54480A5;
const GET_CLOCK_MONTH: u64 = 0x2D44E8FC79EAB1AC;
const GET_CLOCK_YEAR: u64 = 0xE136DCA28C4A48BA;
const GET_CURR_WEATHER_STATE: u64 = 0x0AC679B2342F14F2;
const GET_MISSION_FLAG: u64 = 0xB15CD1CF58771DE1;
const IS_WAYPOINT_ACTIVE: u64 = 0x202B1BBFC6AB5EE4;
const GET_WAYPOINT_COORDS: u64 = 0x29B30D07C3F7873B;
const GET_IS_LOADING_SCREEN_ACTIVE: u64 = 0x71D4BF5890659B0C;
const NETWORK_IS_GAME_IN_PROGRESS: u64 = 0x10FAB35428CCC9D7;
const START_GPS_MULTI_ROUTE: u64 = 0x3D3D15AF7BCAAF83;
const ADD_POINT_TO_GPS_MULTI_ROUTE: u64 = 0x64C59DD6834FA942;
const SET_GPS_MULTI_ROUTE_RENDER: u64 = 0x4426D65E029A4DC0;
const CLEAR_GPS_MULTI_ROUTE: u64 = 0x9E0AB9AAEE87CE28;
const BLIP_ADD_FOR_COORDS: u64 = 0x554D9D53F696D002;
const REMOVE_BLIP: u64 = 0xF2C3C9DA47AAA54A;
const SET_BLIP_SPRITE: u64 = 0x74F74D3207ED525C;
const GET_BOUNTY: u64 = 0x54310AAB97B92816;
const GET_PLAYER_WANTED_LEVEL: u64 = 0xABC532F9098BFD9D;
const CHAL_GET_NUM_RANKS_COMPLETED: u64 = 0x58CB53DB63F84DE9;
const CHAL_GET_MAX_RANKS: u64 = 0x58CB53DB63F84DEA;
const STAT_ID_IS_VALID: u64 = 0xC48FE1971C9743FF;
const STAT_ID_GET_INT: u64 = 0x767FBC2AC802EF3E;
const STAT_ID_GET_FLOAT: u64 = 0xD7AE6C9C9C6AC54D;
const COMPENDIUM_GET_NUM_OF_ENTRIES_IN_CATEGORY: u64 = 0x729D52F61A5A9E22;
const GET_ENTITY_MODEL: u64 = 0xDA76A9F39210D365;
const IS_PED_HUMAN: u64 = 0xB980061DA992779D;
const GET_PED_QUALITY: u64 = 0x7BCC6087D130312A; // 0 poor, 1 good, 2 perfect (pelt stars - 1), -1 none
const NEARBY_EVERY: u32 = 5; // ticks: rescan nearby peds/objects about once a second
const MAX_PEDS: usize = 1024;
const MAX_OBJECTS: usize = 4096;

// Compendium categories; the count native returns how many entries the player has discovered
// (as Evasion3356/Rampagio's unlock menu uses it).
const COMPENDIUM_CATEGORIES: &[(&str, &str)] =
    &[("animals", "ANIMALS"), ("fish", "FISH"), ("herbs", "herbs"), ("horses", "horses"), ("gangs", "GANGS")];

// Story Mode challenge roots, from femga/rdr3_discoveries Stats/Challenges.
const CHALLENGES: &[(&str, &str)] = &[
    ("bandit", "SP_CHAL_BAND_ROOT"), ("explorer", "SP_CHAL_EXPL_ROOT"), ("gambler", "SP_CHAL_GAMB_ROOT"),
    ("herbalist", "SP_CHAL_HERB_ROOT"), ("horseman", "SP_CHAL_HORSE_ROOT"), ("masterHunter", "SP_CHAL_HUNT_ROOT"),
    ("sharpshooter", "SP_CHAL_SHOT_ROOT"), ("survivalist", "SP_CHAL_SURV_ROOT"), ("weaponsExpert", "SP_CHAL_WEAP_ROOT"),
];

const BLIP_STYLE: u64 = 1664425300; // style hash commonly used by RedM scripts for coord blips
const WEATHERS: &[&str] = &[
    "BLIZZARD", "CLOUDS", "DRIZZLE", "FOG", "GROUNDBLIZZARD", "HAIL", "HIGHPRESSURE", "HURRICANE",
    "MISTY", "OVERCAST", "OVERCASTDARK", "RAIN", "SANDSTORM", "SHOWER", "SLEET", "SNOW",
    "SNOWCLEARING", "SNOWLIGHT", "SUNNY", "THUNDER", "THUNDERSTORM", "WHITEOUT",
];

fn log(msg: &str) {
    if let Ok(mut file) = std::fs::OpenOptions::new().create(true).append(true).open("rdr2-companion.log") {
        let _ = writeln!(file, "{msg}");
    }
}

/// RAGE string hash (same as GET_HASH_KEY).
fn joaat(s: &str) -> u32 {
    let mut h: u32 = 0;
    for b in s.bytes() {
        h = h.wrapping_add(b.to_ascii_lowercase() as u32);
        h = h.wrapping_add(h << 10);
        h ^= h >> 6;
    }
    h = h.wrapping_add(h << 3);
    h ^= h >> 11;
    h.wrapping_add(h << 15)
}

fn weather_name(hash: u32) -> Value {
    match WEATHERS.iter().find(|w| joaat(w) == hash) {
        Some(w) => json!(w),
        None => json!(format!("0x{hash:08X}")),
    }
}

#[unsafe(no_mangle)]
extern "system" fn DllMain(module: hook::Module, reason: u32, _: *mut c_void) -> i32 {
    const ATTACH: u32 = 1;
    const DETACH: u32 = 0;
    match (reason, hook::api()) {
        (ATTACH, Some(a)) => unsafe { (a.script_register)(module, script_main) },
        (ATTACH, None) => log("ScriptHookRDR2.dll missing or its exports differ; plugin disabled"),
        (DETACH, Some(a)) => unsafe { (a.script_unregister)(module) },
        _ => {}
    }
    1
}

extern "C" fn script_main() {
    // ScriptHook restarts script main on game reloads; bind the port only once.
    static SERVER: OnceLock<Option<Arc<server::Server>>> = OnceLock::new();
    let srv = SERVER.get_or_init(|| match std::net::TcpListener::bind(ADDR) {
        Ok(l) => {
            log(&format!("rdr2-companion {VERSION} (protocol {PROTOCOL}) listening on ws://{ADDR}"));
            Some(server::start(l))
        }
        Err(e) => {
            log(&format!("cannot listen on {ADDR}: {e}"));
            None
        }
    });
    let mut blip = 0u64;
    let (mut nearby, mut tick, mut online) = (Value::Null, 0u32, false);
    loop {
        if let Some(srv) = srv {
            let commands = srv.take_commands();
            // Story Mode only: in Red Dead Online, send only a "paused" notice and ignore every command.
            let now_online = int(NETWORK_IS_GAME_IN_PROGRESS, &[]) != 0;
            if now_online != online {
                online = now_online;
                log(if online { "online session: plugin paused" } else { "story mode: plugin resumed" });
            }
            if online {
                srv.publish(json!({"type": "paused", "reason": "online", "version": VERSION, "protocol": PROTOCOL}).to_string());
            } else {
                for cmd in commands {
                    handle(&cmd, &mut blip);
                }
            }
            if !online && int(GET_IS_LOADING_SCREEN_ACTIVE, &[]) == 0 {
                if tick % NEARBY_EVERY == 0 {
                    nearby = read_nearby(srv);
                }
                tick = tick.wrapping_add(1);
                let mut state = read_state(srv);
                state["nearby"] = nearby.clone();
                srv.publish(state.to_string());
            }
        }
        wait(TICK_MS);
    }
}

/// Every loaded non-human ped as [model hash, x, y, dead, quality], and every loaded object whose model
/// name a client asked for with watchObjects as [model name, x, y].
fn read_nearby(srv: &server::Server) -> Value {
    let me = int(PLAYER_PED_ID, &[]);
    let model = |e: i32| int(GET_ENTITY_MODEL, &[i(e)]) as u32;
    let xy = |e: i32| {
        let [x, y, _] = vec3(GET_ENTITY_COORDS, &[i(e), 1, 0]);
        [(x * 10.0).round() / 10.0, (y * 10.0).round() / 10.0]
    };
    let peds: Vec<Value> = hook::all_peds(MAX_PEDS)
        .into_iter()
        .filter(|&p| p != me && int(IS_PED_HUMAN, &[i(p)]) == 0)
        .map(|p| {
            let [x, y] = xy(p);
            json!([model(p), x, y, int(IS_ENTITY_DEAD, &[i(p)]) != 0, int(GET_PED_QUALITY, &[i(p)])])
        })
        .collect();
    let wanted: std::collections::HashMap<u32, String> =
        srv.watched(server::WATCH_OBJECTS).into_iter().map(|(name, _)| (joaat(&name), name)).collect();
    let objects: Vec<Value> = if wanted.is_empty() {
        Vec::new()
    } else {
        hook::all_objects(MAX_OBJECTS)
            .into_iter()
            .filter_map(|o| {
                let name = wanted.get(&model(o))?;
                let [x, y] = xy(o);
                Some(json!([name, x, y]))
            })
            .collect()
    };
    json!({ "peds": peds, "objects": objects })
}

fn exists(entity: i32) -> bool {
    entity != 0 && int(DOES_ENTITY_EXIST, &[i(entity)]) != 0
}

fn ped_stats(ped: i32) -> Value {
    let [x, y, z] = vec3(GET_ENTITY_COORDS, &[i(ped), 1, 0]);
    let core = |index| int(GET_ATTRIBUTE_CORE_VALUE, &[i(ped), i(index)]);
    json!({
        "x": x, "y": y, "z": z,
        "heading": float(GET_ENTITY_HEADING, &[i(ped)]),
        "health": int(GET_ENTITY_HEALTH, &[i(ped)]),
        "healthMax": int(GET_ENTITY_MAX_HEALTH, &[i(ped), 0]),
        "stamina": float(GET_PED_STAMINA, &[i(ped)]),
        "staminaMax": float(GET_PED_MAX_STAMINA, &[i(ped)]),
        "healthCore": core(0),
        "staminaCore": core(1),
        "dead": int(IS_ENTITY_DEAD, &[i(ped)]) != 0,
    })
}

fn read_state(srv: &server::Server) -> Value {
    let player = int(PLAYER_ID, &[]);
    let ped = int(PLAYER_PED_ID, &[]);

    let mut me = ped_stats(ped);
    me["deadEye"] = json!(float(GET_PLAYER_DEAD_EYE, &[i(player)]));
    me["deadEyeMax"] = json!(float(GET_PLAYER_MAX_DEAD_EYE, &[i(player), 0]));
    me["deadEyeCore"] = json!(int(GET_ATTRIBUTE_CORE_VALUE, &[i(ped), 2]));
    me["bounty"] = json!(int(GET_BOUNTY, &[i(player)])); // cents
    me["wantedLevel"] = json!(int(GET_PLAYER_WANTED_LEVEL, &[i(player)]));

    let riding = int(IS_PED_ON_MOUNT, &[i(ped)]) != 0;
    let horse = [
        if riding { int(GET_MOUNT, &[i(ped)]) } else { 0 },
        int(GET_SADDLE_HORSE_FOR_PLAYER, &[i(player)]),
        int(GET_LAST_MOUNT, &[i(ped)]),
    ]
    .into_iter()
    .find(|&h| exists(h))
    .map(|h| {
        let mut v = ped_stats(h);
        v["riding"] = json!(riding);
        v
    });

    // Out-params get full 8-byte slots: the game may write a whole script value.
    let mut w = [0u64; 3];
    let [w1, w2, w3] = &mut w;
    call(GET_CURR_WEATHER_STATE, &[p(w1), p(w2), p(w3)]);

    let waypoint = (int(IS_WAYPOINT_ACTIVE, &[]) != 0).then(|| {
        let [x, y, _] = vec3(GET_WAYPOINT_COORDS, &[]);
        json!({ "x": x, "y": y })
    });

    json!({
        "type": "state",
        "version": VERSION,
        "protocol": PROTOCOL,
        "player": me,
        "horse": horse,
        "cash": int(MONEY_GET_CASH_BALANCE, &[]), // cents
        "time": {
            "hour": int(GET_CLOCK_HOURS, &[]),
            "minute": int(GET_CLOCK_MINUTES, &[]),
            "weekday": int(GET_CLOCK_DAY_OF_WEEK, &[]),
            "day": int(GET_CLOCK_DAY_OF_MONTH, &[]),
            "month": int(GET_CLOCK_MONTH, &[]),
            "year": int(GET_CLOCK_YEAR, &[]),
        },
        "weather": {
            "current": weather_name(w[0] as u32),
            "next": weather_name(w[1] as u32),
            "blend": f32::from_bits(w[2] as u32),
        },
        "onMission": int(GET_MISSION_FLAG, &[]) != 0,
        "waypoint": waypoint,
        "challenges": CHALLENGES.iter().map(|&(key, root)| {
            let h = joaat(root) as u64;
            (key.to_owned(), json!({ "rank": int(CHAL_GET_NUM_RANKS_COMPLETED, &[h]), "max": int(CHAL_GET_MAX_RANKS, &[h]) }))
        }).collect::<serde_json::Map<_, _>>(),
        "stats": srv.watched(server::WATCH_STATS).iter().map(|(base, perm)| {
            let key = if perm.is_empty() { base.clone() } else { format!("{base}|{perm}") };
            (key, read_stat(base, perm))
        }).collect::<serde_json::Map<_, _>>(),
        "compendium": COMPENDIUM_CATEGORIES.iter().map(|&(key, category)| {
            (key.to_owned(), json!(int(COMPENDIUM_GET_NUM_OF_ENTRIES_IN_CATEGORY, &[joaat(category) as u64])))
        }).collect::<serde_json::Map<_, _>>(),
    })
}


/// null if the stat id is invalid or unreadable. An empty permutation means hash 0.
fn read_stat(base: &str, perm: &str) -> Value {
    let mut id = [joaat(base) as u64, joaat(perm) as u64]; // StatId: two 8-byte-aligned hashes
    let idp = id.as_mut_ptr() as u64;
    if int(STAT_ID_IS_VALID, &[idp]) == 0 {
        return Value::Null;
    }
    let mut out = 0u64;
    if int(STAT_ID_GET_INT, &[idp, p(&mut out)]) != 0 {
        return json!(out as u32 as i32);
    }
    out = 0;
    if int(STAT_ID_GET_FLOAT, &[idp, p(&mut out)]) != 0 {
        return json!(f32::from_bits(out as u32));
    }
    Value::Null
}

/// Commands arrive from the network: whitelist + range-check everything.
fn handle(cmd: &Value, blip: &mut u64) {
    match cmd["cmd"].as_str() {
        Some("setWaypoint") => {
            let (Some(x), Some(y)) = (cmd["x"].as_f64(), cmd["y"].as_f64()) else { return };
            if x.abs() < 10_000.0 && y.abs() < 10_000.0 {
                set_route(x as f32, y as f32, blip);
            }
        }
        Some("clearWaypoint") => clear_route(blip),
        _ => {} // watch commands are handled per client in server.rs

    }
}

fn clear_route(blip: &mut u64) {
    call(CLEAR_GPS_MULTI_ROUTE, &[]);
    if *blip != 0 {
        call(REMOVE_BLIP, &[p(blip)]);
        *blip = 0;
    }
}

// shortcut: GPS route is drawn from where the player stood when it was set; swap for the real
// player waypoint native once one is confirmed in rdr3_discoveries.
fn set_route(x: f32, y: f32, blip: &mut u64) {
    clear_route(blip);
    let [px, py, pz] = vec3(GET_ENTITY_COORDS, &[i(int(PLAYER_PED_ID, &[])), 1, 0]);
    call(START_GPS_MULTI_ROUTE, &[joaat("COLOR_RED") as u64, 1, 1]);
    call(ADD_POINT_TO_GPS_MULTI_ROUTE, &[f(px), f(py), f(pz), 0]);
    call(ADD_POINT_TO_GPS_MULTI_ROUTE, &[f(x), f(y), f(pz), 0]);
    call(SET_GPS_MULTI_ROUTE_RENDER, &[1]);
    *blip = int(BLIP_ADD_FOR_COORDS, &[BLIP_STYLE, f(x), f(y), f(pz)]) as u32 as u64;
    // Sprite name from femga/rdr3_discoveries textures/blips; the style alone shows a pistol.
    call(SET_BLIP_SPRITE, &[*blip, joaat("blip_code_waypoint") as u64, 1]);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn joaat_matches_game_hashes() {
        assert_eq!(joaat("WEAPON_PISTOL"), 0x1B06D571);
        assert_eq!(joaat("weapon_pistol"), 0x1B06D571);
        // Model hashes as listed in femga/rdr3_discoveries.
        assert_eq!(joaat("s_pickup_goldbar01x"), 0x5F9DA261);
        assert_eq!(joaat("a_c_horse_americanpaint_overo"), 0xE52CB9B2);
        assert_eq!(weather_name(joaat("SUNNY")), json!("SUNNY"));
        assert_eq!(weather_name(0x1234), json!("0x00001234"));
    }
}
