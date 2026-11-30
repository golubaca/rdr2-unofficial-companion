//! Minimal ScriptHookRDR2 bindings, resolved at runtime so the build needs no SDK files.

use std::ffi::c_void;
use std::sync::OnceLock;

pub type Module = *mut c_void;

unsafe extern "system" {
    fn LoadLibraryA(name: *const u8) -> Module;
    fn GetProcAddress(module: Module, name: *const u8) -> *mut c_void;
}

pub struct Api {
    pub script_register: unsafe extern "C" fn(Module, extern "C" fn()),
    pub script_unregister: unsafe extern "C" fn(Module),
    script_wait: unsafe extern "C" fn(u32),
    native_init: unsafe extern "C" fn(u64),
    native_push64: unsafe extern "C" fn(u64),
    native_call: unsafe extern "C" fn() -> *const u64,
    world_get_all_peds: unsafe extern "C" fn(*mut i32, i32) -> i32,
    world_get_all_objects: unsafe extern "C" fn(*mut i32, i32) -> i32,
}

/// None if ScriptHookRDR2.dll is missing or its exports have different names.
pub fn api() -> Option<&'static Api> {
    static API: OnceLock<Option<Api>> = OnceLock::new();
    API.get_or_init(|| unsafe {
        // Nothing else loads ScriptHookRDR2.dll; C++ mods get it via their import table.
        let m = LoadLibraryA(c"ScriptHookRDR2.dll".as_ptr().cast());
        if m.is_null() {
            return None;
        }
        // Exports are MSVC-mangled C++ names (same signatures as the SDK's main.h).
        let get = |name: &std::ffi::CStr| {
            let f = GetProcAddress(m, name.as_ptr().cast());
            (!f.is_null()).then_some(f)
        };
        Some(Api {
            script_register: std::mem::transmute(get(c"?scriptRegister@@YAXPEAUHINSTANCE__@@P6AXXZ@Z")?),
            script_unregister: std::mem::transmute(get(c"?scriptUnregister@@YAXPEAUHINSTANCE__@@@Z")?),
            script_wait: std::mem::transmute(get(c"?scriptWait@@YAXK@Z")?),
            native_init: std::mem::transmute(get(c"?nativeInit@@YAX_K@Z")?),
            native_push64: std::mem::transmute(get(c"?nativePush64@@YAX_K@Z")?),
            native_call: std::mem::transmute(get(c"?nativeCall@@YAPEA_KXZ")?),
            world_get_all_peds: std::mem::transmute(get(c"?worldGetAllPeds@@YAHPEAHH@Z")?),
            world_get_all_objects: std::mem::transmute(get(c"?worldGetAllObjects@@YAHPEAHH@Z")?),
        })
    })
    .as_ref()
}

/// Calls a native. Only valid on the script thread (inside the registered script main).
pub fn call(hash: u64, args: &[u64]) -> *const u64 {
    static ZERO: [u64; 6] = [0; 6];
    let a = api().expect("script main only runs after ScriptHookRDR2 was found");
    let r = unsafe {
        (a.native_init)(hash);
        for &v in args {
            (a.native_push64)(v);
        }
        (a.native_call)()
    };
    // A bad hash (e.g. after a game update) must not take the game down.
    if r.is_null() { ZERO.as_ptr() } else { r }
}

pub fn int(hash: u64, args: &[u64]) -> i32 {
    unsafe { *call(hash, args).cast::<i32>() }
}

pub fn float(hash: u64, args: &[u64]) -> f32 {
    unsafe { *call(hash, args).cast::<f32>() }
}

/// Native Vector3 is three floats, each padded to 8 bytes.
pub fn vec3(hash: u64, args: &[u64]) -> [f32; 3] {
    let r = call(hash, args).cast::<f32>();
    unsafe { [*r, *r.add(2), *r.add(4)] }
}

/// Handles of the peds / objects the game has loaded around the player (at most `max`). Script thread only.
pub fn all_peds(max: usize) -> Vec<i32> {
    all(api().expect("script thread").world_get_all_peds, max)
}
pub fn all_objects(max: usize) -> Vec<i32> {
    all(api().expect("script thread").world_get_all_objects, max)
}
fn all(get: unsafe extern "C" fn(*mut i32, i32) -> i32, max: usize) -> Vec<i32> {
    let mut buf = vec![0; max];
    let n = unsafe { get(buf.as_mut_ptr(), max as i32) };
    buf.truncate(n.clamp(0, max as i32) as usize);
    buf
}

pub fn wait(ms: u32) {
    if let Some(a) = api() {
        unsafe { (a.script_wait)(ms) }
    }
}

// Argument encoders: every native argument is pushed as one 64-bit slot.
pub fn i(v: i32) -> u64 {
    v as u32 as u64
}
pub fn f(v: f32) -> u64 {
    v.to_bits() as u64
}
pub fn p(slot: &mut u64) -> u64 {
    slot as *mut u64 as u64
}
