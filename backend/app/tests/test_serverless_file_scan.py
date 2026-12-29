import builtins


def test_serverless_file_scan_fallback(client, monkeypatch):
    """When isolated Celery worker is absent (e.g. Vercel), POST /scan/file runs static + reputation inline."""
    real_import = builtins.__import__

    def fake_import(name, globals=None, locals=None, fromlist=(), level=0):
        if "workers.isolated" in name or (level > 0 and "workers.isolated" in str(name)):
            raise ImportError("isolated worker not installed")
        return real_import(name, globals, locals, fromlist, level)

    monkeypatch.setattr(builtins, "__import__", fake_import)

    # Disguised PE executable renamed as .jpg should be caught by static inspection
    r = client.post(
        "/api/v1/scan/file",
        files={"file": ("photo.jpg", b"MZ\x90\x00\x03\x00\x00\x00fake-exe-payload", "image/jpeg")},
        data={"consent": "true"},
    )
    assert r.status_code == 202
    data = r.json()["data"]
    assert data["status"] == "completed"
    assert data["data"]["detected_type"] == "pe"
    codes = {f["code"] for f in data["findings"]}
    assert "file_type_mismatch" in codes
    assert "file_executable" in codes


def test_serverless_ocr_groq_fallback(client, monkeypatch):
    """When isolated Tesseract worker is absent (Vercel), POST /scan/message/ocr uses Groq Vision."""
    import app.api.v1.scans as scans_mod

    real_import = builtins.__import__

    def fake_import(name, globals=None, locals=None, fromlist=(), level=0):
        if "workers.isolated" in name or (level > 0 and "workers.isolated" in str(name)):
            raise ImportError("isolated worker not installed")
        return real_import(name, globals, locals, fromlist, level)

    monkeypatch.setattr(builtins, "__import__", fake_import)
    monkeypatch.setattr(scans_mod, "_ocr_via_groq", lambda data, kind: "សូមផ្ញើ OTP មកខ្ញុំ")

    # Minimal valid PNG header
    png = b"\x89PNG\r\n\x1a\n" + b"\x00" * 32
    r = client.post(
        "/api/v1/scan/message/ocr",
        files={"image": ("shot.png", png, "image/png")},
        data={"consent": "true"},
    )
    assert r.status_code == 200
    assert r.json()["data"]["text"] == "សូមផ្ញើ OTP មកខ្ញុំ"

