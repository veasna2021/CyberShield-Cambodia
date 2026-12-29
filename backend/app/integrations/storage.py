"""S3-compatible object storage. Evidence is encrypted before it leaves the API process."""
import io
import uuid
from functools import lru_cache

from minio import Minio
from minio.error import S3Error

from ..core.config import get_settings
from ..security.crypto import decrypt, encrypt


@lru_cache
def client() -> Minio:
    s = get_settings()
    return Minio(s.s3_endpoint, access_key=s.s3_access_key, secret_key=s.s3_secret_key, secure=s.s3_secure)


def ensure_buckets() -> None:
    for bucket in (get_settings().bucket_quarantine, get_settings().bucket_evidence):
        try:
            if not client().bucket_exists(bucket):
                client().make_bucket(bucket)
        except S3Error as e:
            if e.code not in ("BucketAlreadyOwnedByYou", "BucketAlreadyExists"):
                raise


def put(bucket: str, data: bytes) -> str:
    key = uuid.uuid4().hex
    client().put_object(bucket, key, io.BytesIO(data), len(data), content_type="application/octet-stream")
    return key


def get(bucket: str, key: str) -> bytes:
    response = client().get_object(bucket, key)
    try:
        return response.read()
    finally:
        response.close()
        response.release_conn()


def delete(bucket: str, key: str) -> None:
    client().remove_object(bucket, key)


def put_evidence(data: bytes, context: str) -> str:
    return put(get_settings().bucket_evidence, encrypt(data, context.encode()))


def get_evidence(key: str, context: str) -> bytes:
    return decrypt(get(get_settings().bucket_evidence, key), context.encode())
