#!/usr/bin/env python3
"""Packs and checks CRX3 files (Chrome's signed extension format) with the
standard library and the openssl command, so CI can sign without Chrome.

    crx3.py pack <extension dir> <key.pem> <out.crx>
    crx3.py verify <file.crx>          # prints the extension ID

A CRX3 is "Cr24", version 3, a header (protobuf CrxFileHeader), then the
zip. The header holds the RSA public key and a SHA-256 signature over
"CRX3 SignedData\\0" + len(signed_header_data) + signed_header_data + zip,
where signed_header_data names the CRX ID: the public key's SHA-256,
first 16 bytes (the extension ID is those, hex, with 0-f as a-p).
"""
import hashlib
import io
import os
import struct
import subprocess
import sys
import tempfile
import zipfile

MAGIC = b"Cr24"
SIGNED_PREFIX = b"CRX3 SignedData\x00"


def varint(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        out.append(b | (0x80 if n else 0))
        if not n:
            return bytes(out)


def field(num, data):  # a length-delimited protobuf field
    return varint(num << 3 | 2) + varint(len(data)) + data


def fields(buf):  # (number, bytes) for each length-delimited field
    i = 0
    while i < len(buf):
        tag, i = read_varint(buf, i)
        if tag & 7 != 2:
            raise ValueError(f"unexpected wire type {tag & 7}")
        n, i = read_varint(buf, i)
        yield tag >> 3, buf[i : i + n]
        i += n


def read_varint(buf, i):
    n = shift = 0
    while True:
        b = buf[i]
        i += 1
        n |= (b & 0x7F) << shift
        shift += 7
        if not b & 0x80:
            return n, i


def ext_id(crx_id):
    return "".join("abcdefghijklmnop"[int(c, 16)] for c in crx_id.hex())


def openssl(*args, data=None):
    return subprocess.run(["openssl", *args], input=data, capture_output=True, check=True).stdout


def zip_dir(src):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for root, dirs, files in os.walk(src):
            dirs.sort()
            for f in sorted(files):
                path = os.path.join(root, f)
                info = zipfile.ZipInfo(os.path.relpath(path, src), (1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = 0o644 << 16
                z.writestr(info, open(path, "rb").read())
    return buf.getvalue()


def pack(src, key, out):
    pub = openssl("pkey", "-in", key, "-pubout", "-outform", "DER")
    crx_id = hashlib.sha256(pub).digest()[:16]
    signed = field(1, crx_id)
    archive = zip_dir(src)
    sig = openssl(
        "dgst", "-sha256", "-sign", key,
        data=SIGNED_PREFIX + struct.pack("<I", len(signed)) + signed + archive,
    )
    header = field(2, field(1, pub) + field(2, sig)) + field(10000, signed)
    with open(out, "wb") as f:
        f.write(MAGIC + struct.pack("<II", 3, len(header)) + header + archive)
    return ext_id(crx_id)


def verify(path):
    data = open(path, "rb").read()
    if data[:4] != MAGIC or struct.unpack("<I", data[4:8])[0] != 3:
        raise ValueError("not a CRX3 file")
    (hlen,) = struct.unpack("<I", data[8:12])
    header, archive = data[12 : 12 + hlen], data[12 + hlen :]
    proofs, signed = [], None
    for num, val in fields(header):
        if num == 2:
            proofs.append(dict(fields(val)))
        elif num == 10000:
            signed = val
    crx_id = dict(fields(signed))[1]
    with tempfile.TemporaryDirectory() as d:
        for p in proofs:
            if hashlib.sha256(p[1]).digest()[:16] != crx_id:
                continue  # another key's proof; the ID's must be there
            open(f"{d}/pub.der", "wb").write(p[1])
            open(f"{d}/sig", "wb").write(p[2])
            r = subprocess.run(
                ["openssl", "dgst", "-sha256", "-keyform", "DER", "-verify", f"{d}/pub.der",
                 "-signature", f"{d}/sig"],
                input=SIGNED_PREFIX + struct.pack("<I", len(signed)) + signed + archive,
                capture_output=True,
            )
            if r.returncode == 0:
                zipfile.ZipFile(io.BytesIO(archive)).testzip()
                return ext_id(crx_id)
    raise ValueError("no valid signature from the key the ID names")


if __name__ == "__main__":
    cmd, *args = sys.argv[1:]
    print({"pack": pack, "verify": verify}[cmd](*args))
