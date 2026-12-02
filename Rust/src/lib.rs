//! C ABI used by the Swift wrapper. See tokenizers_rc.h for ownership.
use std::ffi::{CStr, c_char};
use std::panic::catch_unwind;
use std::ptr;
use std::slice;
use tokenizers::pipeline::{EncodeOptions, Token, Tokenizer};

#[repr(C)]
pub struct Ids {
    data: *const u32,
    count: usize,
}

#[repr(C)]
pub struct Text {
    data: *const u8,
    count: usize,
}

#[unsafe(no_mangle)]
unsafe extern "C" fn tokenizer_rc_open(path: *const c_char) -> *mut Tokenizer {
    catch_unwind(|| {
        let path = unsafe { CStr::from_ptr(path) }.to_str().ok()?;
        let canonical = tokenizers::canonicalize_file(path).ok()?;
        let tokenizer = tokenizers::from_json(&canonical).ok()?;
        Some(Box::into_raw(Box::new(tokenizer)))
    })
    .ok()
    .flatten()
    .unwrap_or(ptr::null_mut())
}

#[unsafe(no_mangle)]
unsafe extern "C" fn tokenizer_rc_close(tokenizer: *mut Tokenizer) {
    drop(unsafe { Box::from_raw(tokenizer) });
}

#[unsafe(no_mangle)]
unsafe extern "C" fn tokenizer_rc_encode(
    tokenizer: &Tokenizer,
    text: *const u8,
    count: usize,
    add_special_tokens: bool,
    out: &mut Ids,
) -> bool {
    catch_unwind(|| {
        let text = if count == 0 {
            &[]
        } else {
            unsafe { slice::from_raw_parts(text, count) }
        };
        let text = str::from_utf8(text).ok()?;
        let mut options = EncodeOptions::default();
        options.add_special_tokens = add_special_tokens;
        let mut tokens = Vec::with_capacity(text.len() / 4);
        tokenizer.encode_into(text, &options, &mut tokens).ok()?;
        Some(tokens.into_boxed_slice())
    })
    .ok()
    .flatten()
    .is_some_and(|tokens| {
        let count = tokens.len();
        // Token is repr(transparent) over u32 in this pinned Tokenizers release.
        let data = Box::into_raw(tokens).cast::<Token>().cast::<u32>();
        *out = Ids { data, count };
        true
    })
}

#[unsafe(no_mangle)]
unsafe extern "C" fn tokenizer_rc_decode(
    tokenizer: &Tokenizer,
    ids: *const u32,
    count: usize,
    skip_special_tokens: bool,
    out: &mut Text,
) -> bool {
    catch_unwind(|| {
        let ids = if count == 0 {
            &[]
        } else {
            unsafe { slice::from_raw_parts(ids, count) }
        };
        tokenizer.decode(ids, skip_special_tokens).ok()
    })
    .ok()
    .flatten()
    .is_some_and(|text| {
        let bytes = text.into_bytes().into_boxed_slice();
        let count = bytes.len();
        let data = Box::into_raw(bytes).cast::<u8>();
        *out = Text { data, count };
        true
    })
}

#[unsafe(no_mangle)]
unsafe extern "C" fn tokenizer_rc_free_ids(ids: Ids) {
    // Rebuild the original boxed Token slice using its length.
    let tokens = ptr::slice_from_raw_parts_mut(ids.data.cast_mut().cast::<Token>(), ids.count);
    drop(unsafe { Box::from_raw(tokens) });
}

#[unsafe(no_mangle)]
unsafe extern "C" fn tokenizer_rc_free_text(text: Text) {
    let bytes = ptr::slice_from_raw_parts_mut(text.data.cast_mut(), text.count);
    drop(unsafe { Box::from_raw(bytes) });
}
