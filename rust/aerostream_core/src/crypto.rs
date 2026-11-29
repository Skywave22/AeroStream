//! Crypto helpers for plugins (`crypto.decryptAES`, PBKDF2).

use aes::cipher::{block_padding::Pkcs7, BlockDecryptMut, KeyIvInit};
use aes::Aes256;
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use cbc::Decryptor;
use pbkdf2::pbkdf2_hmac;
use sha2::Sha256;

type Aes256CbcDec = Decryptor<Aes256>;

fn b64_decode(s: &str) -> Vec<u8> {
    B64.decode(s.trim()).unwrap_or_default()
}

/// AES-256-CBC decrypt. Inputs are base64; output is UTF-8 text.
pub fn decrypt_aes_cbc(data_b64: &str, key_b64: &str, iv_b64: &str) -> String {
    let data = b64_decode(data_b64);
    let key = b64_decode(key_b64);
    let iv = b64_decode(iv_b64);
    if key.len() != 32 || iv.len() != 16 || data.is_empty() {
        return String::new();
    }
    match Aes256CbcDec::new_from_slices(&key, &iv) {
        Ok(c) => c
            .decrypt_padded_vec_mut::<Pkcs7>(&data)
            .map(|v| String::from_utf8_lossy(&v).to_string())
            .unwrap_or_default(),
        Err(_) => String::new(),
    }
}

/// PBKDF2-HMAC-SHA256 → base64 key.
pub fn pbkdf2(password: &str, salt_b64: &str, iterations: u32, key_length: usize) -> String {
    let salt = b64_decode(salt_b64);
    let mut out = vec![0u8; key_length.max(1)];
    let _ = pbkdf2_hmac::<Sha256>(password.as_bytes(), &salt, iterations.max(1), &mut out);
    B64.encode(out)
}
