from argon2 import PasswordHasher
from argon2.exceptions import Argon2Error, InvalidHashError

_hasher = PasswordHasher()
# Verified when the account does not exist, so timing does not reveal registered emails.
_DUMMY = _hasher.hash("cybershield-timing-equalizer")
_COMMON = {"password", "password1", "password123", "1234567890", "qwertyuiop", "cambodia123", "iloveyou123",
           "1111111111", "0123456789", "12345678910", "administrator"}


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password: str, hashed: str | None) -> bool:
    try:
        _hasher.verify(hashed or _DUMMY, password)
        return hashed is not None
    except (Argon2Error, InvalidHashError):
        return False


def password_problem(password: str, email: str = "") -> str | None:
    if len(password) < 10:
        return "Use at least 10 characters"
    if password.lower() in _COMMON or len(set(password)) < 5:
        return "This password is too easy to guess"
    if email and email.split("@")[0].lower() in password.lower() and len(email.split("@")[0]) > 3:
        return "Do not use your email in the password"
    return None
