import hashlib
import json


def commission_digest(commission: dict) -> str:
    return hashlib.sha256(
        json.dumps(commission, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    ).hexdigest()
