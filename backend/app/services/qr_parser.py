"""EMVCo merchant-presented QR and KHQR parsing. Structure only: it never proves who the merchant is."""
import re
from datetime import UTC, datetime

CURRENCIES = {"840": "USD", "116": "KHR"}


class QrError(ValueError):
    pass


def crc16(data: str) -> str:
    crc = 0xFFFF
    for byte in data.encode("utf-8"):
        crc ^= byte << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) & 0xFFFF if crc & 0x8000 else (crc << 1) & 0xFFFF
    return f"{crc:04X}"


def parse_tlv(data: str) -> dict[str, str]:
    out: dict[str, str] = {}
    i = 0
    while i < len(data):
        tag, length = data[i:i + 2], data[i + 2:i + 4]
        if len(tag) < 2 or not tag.isdigit() or not re.fullmatch(r"[0-9]{2}", length):
            raise QrError("malformed field")
        value = data[i + 4:i + 4 + int(length)]
        if len(value) != int(length) or tag in out:
            raise QrError("malformed field")
        out[tag] = value
        i += 4 + int(length)
    return out


def looks_like_emv(payload: str) -> bool:
    return payload.startswith("000201")


def parse_payment(payload: str) -> dict:
    try:
        tags = parse_tlv(payload)
    except QrError:
        return {"format_valid": False, "checksum_valid": False, "errors": ["malformed"], "is_khqr": False}
    errors = [name for tag, name in {"52": "merchant_category", "53": "currency", "58": "country",
                                     "59": "merchant_name", "60": "merchant_city", "63": "checksum"}.items()
              if tag not in tags]
    checksum = tags.get("63", "")
    checksum_valid = payload[-8:-4] == "6304" and crc16(payload[:-4]) == checksum.upper()
    account = None
    scheme = None
    for tag in ("29", "30"):
        if tag in tags:
            try:
                sub = parse_tlv(tags[tag])
            except QrError:
                errors.append("account")
                continue
            if "@" in sub.get("00", ""):
                scheme = "khqr_individual" if tag == "29" else "khqr_merchant"
                account = {"bakong_account": sub["00"], "merchant_id": sub.get("01"), "acquiring_bank": sub.get("02")}
    if not any(f"{i:02d}" in tags for i in range(2, 52)):
        errors.append("account")
    amount = tags.get("54")
    if amount is not None and not re.fullmatch(r"\d{1,13}(\.\d{0,2})?", amount):
        errors.append("amount")
        amount = None
    expired = False
    if "99" in tags:
        try:
            exp = parse_tlv(tags["99"]).get("01")
            expired = bool(exp) and int(exp) / 1000 < datetime.now(UTC).timestamp()
        except (QrError, ValueError):
            pass
    method = tags.get("01")
    return {
        "format_valid": not errors, "checksum_valid": checksum_valid, "errors": errors,
        "is_khqr": scheme is not None, "scheme": scheme or "emvco",
        "merchant_name": tags.get("59"), "merchant_city": tags.get("60"), "country": tags.get("58"),
        "currency": CURRENCIES.get(tags.get("53", ""), tags.get("53")), "amount": amount,
        "qr_type": "dynamic" if method == "12" else "static", "account": account, "expired": expired,
        "merchant_verified": False,
    }
