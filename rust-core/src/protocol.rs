/// Sanitize filenames matching `WebController::sanitizeFilename` in `web_ui.h`.
pub fn sanitize_filename(raw: &str) -> String {
    let base = raw.rsplit(['/', '\\']).next().unwrap_or("media.bin");
    let mut out = String::new();
    for ch in base.chars() {
        if out.len() >= 26 {
            break;
        }
        if ch.is_ascii_alphanumeric() || ch == '_' || ch == '-' || ch == '.' {
            out.push(ch);
        }
    }
    if out.is_empty() || out == "." || out == ".." {
        "media.bin".to_string()
    } else {
        out
    }
}

/// Build an RFC-compliant `multipart/form-data` payload for `POST /api/upload?type=...`.
pub fn build_multipart_upload(file_bytes: &[u8], filename: &str, boundary: &str) -> Vec<u8> {
    let safe = sanitize_filename(filename);
    let header = format!(
        "--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{safe}\"\r\nContent-Type: application/octet-stream\r\n\r\n"
    );
    let footer = format!("\r\n--{boundary}--\r\n");

    let mut body = Vec::with_capacity(header.len() + file_bytes.len() + footer.len());
    body.extend_from_slice(header.as_bytes());
    body.extend_from_slice(file_bytes);
    body.extend_from_slice(footer.as_bytes());
    body
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn multipart_contains_file_and_boundary() {
        let body = build_multipart_upload(&[1, 2, 3], "folder/my icon!.rgb565", "BOUND123");
        let s = String::from_utf8_lossy(&body);
        assert!(s.starts_with("--BOUND123\r\n"));
        assert!(s.contains("filename=\"myicon.rgb565\""));
        assert!(s.ends_with("--BOUND123--\r\n"));
    }
}
