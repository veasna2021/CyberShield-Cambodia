"""Static file inspection. Files are read as bytes and never executed or rendered."""
import io
import re
import zipfile

MAX_ENTRIES = 2000
MAX_TOTAL = 300 * 1024 * 1024
MAX_RATIO = 200
MAX_MEMBER_READ = 4 * 1024 * 1024

EXPECTED = {
    "apk": {"apk"}, "pdf": {"pdf"}, "docx": {"docx"}, "docm": {"docx"}, "xlsx": {"xlsx"}, "xlsm": {"xlsx"},
    "pptx": {"pptx"}, "zip": {"zip", "docx", "xlsx", "pptx"}, "jar": {"zip"}, "exe": {"pe"}, "dll": {"pe"},
    "png": {"png"}, "jpg": {"jpeg"}, "jpeg": {"jpeg"}, "gif": {"gif"}, "webp": {"webp"},
    "doc": {"ole"}, "xls": {"ole"}, "rar": {"rar"}, "7z": {"7z"},
}
SCRIPT_EXT = {"js", "vbs", "ps1", "bat", "cmd", "sh", "hta", "wsf", "jse", "vbe", "py", "scr", "lnk", "reg"}
PROGRAM_EXT = SCRIPT_EXT | {"exe", "dll", "apk", "msi", "com", "pif", "jar", "dex"}
DANGEROUS_PERMS = {
    "android.permission.READ_SMS", "android.permission.RECEIVE_SMS", "android.permission.SEND_SMS",
    "android.permission.BIND_ACCESSIBILITY_SERVICE", "android.permission.BIND_DEVICE_ADMIN",
    "android.permission.SYSTEM_ALERT_WINDOW", "android.permission.REQUEST_INSTALL_PACKAGES",
    "android.permission.BIND_NOTIFICATION_LISTENER_SERVICE", "android.permission.READ_CALL_LOG",
}


def _ext(name: str) -> str:
    return name.rsplit(".", 1)[-1].lower() if "." in name else ""


def detect_type(data: bytes, names: set[str] | None = None) -> str:
    head = data[:16]
    if head.startswith(b"PK\x03\x04") or head.startswith(b"PK\x05\x06"):
        names = names or set()
        if "AndroidManifest.xml" in names:
            return "apk"
        if "[Content_Types].xml" in names:
            for prefix, kind in (("word/", "docx"), ("xl/", "xlsx"), ("ppt/", "pptx")):
                if any(n.startswith(prefix) for n in names):
                    return kind
        return "zip"
    if head[:2] == b"MZ":
        return "pe"
    for magic, kind in ((b"\x7fELF", "elf"), (b"\x89PNG\r\n\x1a\n", "png"), (b"\xff\xd8\xff", "jpeg"),
                        (b"GIF8", "gif"), (b"Rar!", "rar"), (b"7z\xbc\xaf\x27\x1c", "7z"),
                        (b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1", "ole"), (b"dex\n", "dex"), (b"L\x00\x00\x00\x01\x14\x02", "lnk")):
        if head.startswith(magic):
            return kind
    if head[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    if b"%PDF-" in data[:1024]:
        return "pdf"
    if head.startswith(b"#!"):
        return "script"
    sample = data[:4096]
    if sample and b"\x00" not in sample:
        try:
            sample.decode("utf-8", errors="strict" if len(data) <= 4096 else "ignore")
            if re.search(rb"(?i)(powershell|wscript|createobject|<script|eval\(|@echo off)", sample):
                return "script"
            return "text"
        except UnicodeDecodeError:
            pass
    return "unknown"


def _manifest_permissions(blob: bytes) -> list[str]:
    """Binary AndroidManifest stores strings as UTF-16LE or UTF-8; look for both without a full parser."""
    return sorted(p for p in DANGEROUS_PERMS if p.encode("utf-16-le") in blob or p.encode() in blob)


def inspect(filename: str, data: bytes) -> dict:
    """Returns {detected_type, codes: [(finding_code, evidence)], metadata}."""
    codes: list[tuple[str, str | None]] = []
    meta: dict = {}
    names: set[str] = set()
    archive = None
    if data[:2] == b"PK":
        try:
            archive = zipfile.ZipFile(io.BytesIO(data))
            infos = archive.infolist()
            names = {i.filename for i in infos[:MAX_ENTRIES]}
            total = sum(i.file_size for i in infos)
            packed = sum(i.compress_size for i in infos) or 1
            meta["entries"] = len(infos)
            meta["unpacked_size"] = total
            if len(infos) > MAX_ENTRIES or total > MAX_TOTAL or (total / packed > MAX_RATIO and total > 10_000_000):
                codes.append(("file_archive_bomb", f"{len(infos)} files, {total} bytes"))
                archive = None
        except (zipfile.BadZipFile, ValueError, OverflowError):
            archive = None
            meta["archive_error"] = True
    kind = detect_type(data, names)
    ext = _ext(filename)
    parts = filename.lower().split(".")
    if len(parts) > 2 and parts[-1] in PROGRAM_EXT and parts[-2] in EXPECTED and parts[-2] != parts[-1]:
        codes.append(("file_double_extension", f".{parts[-2]}.{parts[-1]}"))
    if ext in EXPECTED and kind not in EXPECTED[ext]:
        codes.append(("file_type_mismatch", f".{ext} → {kind}"))
    elif ext not in PROGRAM_EXT and ext not in ("", "bin", "so") and kind in ("pe", "elf", "apk", "dex"):
        codes.append(("file_type_mismatch", f".{ext} → {kind}"))
    if kind == "apk" or ext in ("apk", "xapk"):
        codes.append(("file_apk", None))
    if kind in ("pe", "elf", "script", "lnk", "dex") or ext in SCRIPT_EXT:
        codes.append(("file_executable", kind))
    if kind == "pdf":
        active = [k.decode() for k in (b"/JavaScript", b"/Launch", b"/OpenAction", b"/EmbeddedFile") if k in data]
        if {"/JavaScript", "/Launch", "/EmbeddedFile"} & set(active):
            codes.append(("file_pdf_active", ", ".join(active)))
    if archive is not None:
        infos = archive.infolist()
        if any(i.flag_bits & 1 for i in infos):
            codes.append(("file_archive_encrypted", None))
        if any(n.lower().endswith("vbaproject.bin") for n in names):
            codes.append(("file_macro", None))
        if kind == "apk":
            info = archive.getinfo("AndroidManifest.xml")
            if info.file_size <= MAX_MEMBER_READ and not info.flag_bits & 1:
                try:
                    with archive.open(info) as fh:
                        perms = _manifest_permissions(fh.read(MAX_MEMBER_READ))
                    meta["sensitive_permissions"] = [p.rsplit(".", 1)[1] for p in perms]
                    if perms:
                        codes.append(("file_apk_permissions", ", ".join(meta["sensitive_permissions"])[:160]))
                except (zipfile.BadZipFile, NotImplementedError, OSError, RuntimeError):
                    meta["manifest_error"] = True
        elif kind == "zip":
            bad = [n for n in sorted(names) if _ext(n) in PROGRAM_EXT]
            if bad:
                codes.append(("file_archive_danger", bad[0][-80:]))
    return {"detected_type": kind, "codes": codes, "metadata": meta}
