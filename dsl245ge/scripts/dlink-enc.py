#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""
dlink-enc.py — أدوات صورة D-Link DSL-245GE (EcoNet EN7516)

الصورة الأصلية بتاعة D-Link من نوع "4RDH": هيدر 256 بايت زي صورة
tclinux.trx بتاعة OpenWrt بالظبط، بس الحمولة (كيرنل + روت فس) مشفّرة
AES-128-CBC بمفتاح ثابت في البووت لودر.

الاستخدام:
  dlink-enc.py info    <image.bin>
  dlink-enc.py decrypt <image.bin> <out.bin>
  dlink-enc.py encrypt <tclinux.trx> <out_enc.bin>

متحقَّق منه: فك تشفير صورة D-Link DSL-245GE AU 1.01 وإعادة تشفيرها تطلع
نفس البايتات بالظبط، و CRC الهيدر مطابق.

المفتاح والـIV من أداة HexF العامة (DLink HDR4 Decryptor):
https://gist.github.com/HexF/81f027aeaa250f38e7a1f8740ab3d1e6
"""

import binascii
import shutil
import struct
import subprocess
import sys

KEY = bytes.fromhex("11223344556677889900aabbccddeeff")
IV = bytes.fromhex("a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5")
HDRLEN = 0x100
CRC_XOR = 0xA5A5A5A5


# ---------------------------------------------------------------- AES-128
def _xtime(a):
    a <<= 1
    return (a ^ 0x11B) & 0xFF if a & 0x100 else a


def _expand_key(key):
    sbox = _SBOX
    w = [list(key[i:i + 4]) for i in range(0, 16, 4)]
    rcon = 1
    for i in range(4, 44):
        t = list(w[i - 1])
        if i % 4 == 0:
            t = t[1:] + t[:1]
            t = [sbox[b] for b in t]
            t[0] ^= rcon
            rcon = _xtime(rcon)
        w.append([w[i - 4][j] ^ t[j] for j in range(4)])
    return w


def _encrypt_block(block, w):
    s = [b ^ k for b, k in zip(block, _flatten(w, 0))]
    for rnd in range(1, 11):
        s = [_SBOX[b] for b in s]
        s = [s[0], s[5], s[10], s[15], s[4], s[9], s[14], s[3],
             s[8], s[13], s[2], s[7], s[12], s[1], s[6], s[11]]
        if rnd != 10:
            ns = []
            for c in range(4):
                a = s[4 * c:4 * c + 4]
                ns += [
                    _xtime(a[0]) ^ _xtime(a[1]) ^ a[1] ^ a[2] ^ a[3],
                    a[0] ^ _xtime(a[1]) ^ _xtime(a[2]) ^ a[2] ^ a[3],
                    a[0] ^ a[1] ^ _xtime(a[2]) ^ _xtime(a[3]) ^ a[3],
                    _xtime(a[0]) ^ a[0] ^ a[1] ^ a[2] ^ _xtime(a[3]),
                ]
            s = ns
        s = [b ^ k for b, k in zip(s, _flatten(w, rnd))]
    return s


def _decrypt_block(block, w):
    s = [b ^ k for b, k in zip(block, _flatten(w, 10))]
    for rnd in range(9, -1, -1):
        s = [s[0], s[13], s[10], s[7], s[4], s[1], s[14], s[11],
             s[8], s[5], s[2], s[15], s[12], s[9], s[6], s[3]]
        s = [_INV_SBOX[b] for b in s]
        s = [b ^ k for b, k in zip(s, _flatten(w, rnd))]
        if rnd:
            ns = []
            for c in range(4):
                a = s[4 * c:4 * c + 4]
                ns += [
                    _gmul(a[0], 14) ^ _gmul(a[1], 11) ^ _gmul(a[2], 13) ^ _gmul(a[3], 9),
                    _gmul(a[0], 9) ^ _gmul(a[1], 14) ^ _gmul(a[2], 11) ^ _gmul(a[3], 13),
                    _gmul(a[0], 13) ^ _gmul(a[1], 9) ^ _gmul(a[2], 14) ^ _gmul(a[3], 11),
                    _gmul(a[0], 11) ^ _gmul(a[1], 13) ^ _gmul(a[2], 9) ^ _gmul(a[3], 14),
                ]
            s = ns
    return s


def _gmul(a, b):
    p = 0
    for _ in range(8):
        if b & 1:
            p ^= a
        b >>= 1
        a = _xtime(a)
    return p


def _flatten(w, rnd):
    out = []
    for i in range(4):
        out += w[4 * rnd + i]
    return out


def _openssl(data, decrypt):
    """نفس العملية بـopenssl لو موجود (أسرع بكتير للصور الكبيرة)."""
    args = ["openssl", "enc", "-aes-128-cbc", "-K", KEY.hex(),
            "-iv", IV.hex(), "-nopad"]
    if decrypt:
        args.insert(2, "-d")
    return subprocess.run(args, input=data, stdout=subprocess.PIPE,
                          check=True).stdout


def aes_cbc(data, decrypt):
    if shutil.which("openssl"):
        return _openssl(data, decrypt)
    return cbc_decrypt(data) if decrypt else cbc_encrypt(data)


def cbc_encrypt(data):
    w = _expand_key(KEY)
    out = bytearray()
    prev = list(IV)
    for i in range(0, len(data), 16):
        blk = [data[i + j] ^ prev[j] for j in range(16)]
        prev = _encrypt_block(blk, w)
        out += bytes(prev)
    return bytes(out)


def cbc_decrypt(data):
    w = _expand_key(KEY)
    out = bytearray()
    prev = list(IV)
    for i in range(0, len(data), 16):
        blk = list(data[i:i + 16])
        dec = _decrypt_block(blk, w)
        out += bytes([dec[j] ^ prev[j] for j in range(16)])
        prev = blk
    return bytes(out)


# ---------------------------------------------------------------- header
def parse_header(buf):
    magic, hsize, flen, crc = struct.unpack(">4sLLL", buf[:16])
    version = buf[0x10:0x30].split(b"\x00")[0].decode("ascii", "replace")
    custver = buf[0x30:0x50].split(b"\x00")[0].decode("ascii", "replace")
    ksize, rsize, romsize = struct.unpack(">LLL", buf[0x50:0x5C])
    model = buf[0x5C:0x7C].split(b"\x00")[0].decode("ascii", "replace")
    loadaddr = struct.unpack(">L", buf[0x7C:0x80])[0]
    return dict(magic=magic, hsize=hsize, flen=flen, crc=crc, version=version,
                custver=custver, ksize=ksize, rsize=rsize, romsize=romsize,
                model=model, loadaddr=loadaddr)


def jamcrc(data):
    return binascii.crc32(data) ^ 0xFFFFFFFF


def cmd_info(path):
    buf = open(path, "rb").read()
    h = parse_header(buf)
    print(f"magic      {h['magic'].decode('ascii', 'replace')}")
    print(f"header len {h['hsize']} bytes")
    print(f"file len   {h['flen']} bytes (actual {len(buf)})")
    print(f"crc        {h['crc']:#010x}")
    print(f"version    {h['version']!r}")
    print(f"customer   {h['custver']!r}")
    print(f"model      {h['model']!r}")
    print(f"kernel     {h['ksize']} bytes")
    print(f"rootfs     {h['rsize']} bytes")
    print(f"romfile    {h['romsize']} bytes")
    print(f"loadaddr   {h['loadaddr']:#010x}")
    enc = h["magic"] == b"4RDH"
    print(f"encrypted  {'yes' if enc else 'no'}")


def payload_of(buf):
    h = parse_header(buf)
    end = h["flen"] - (h["flen"] % 16) + 16
    return buf[HDRLEN:end], h


def cmd_decrypt(src, dst):
    buf = open(src, "rb").read()
    if buf[:4] != b"4RDH":
        sys.exit("مش صورة 4RDH مشفّرة")
    payload, h = payload_of(buf)
    plain = aes_cbc(payload, True)[:h["flen"] - HDRLEN]
    calc = jamcrc(plain) ^ CRC_XOR
    print(f"crc header {h['crc']:#010x} / calculated {calc:#010x} -> "
          f"{'OK' if calc == h['crc'] else 'MISMATCH'}")
    out = buf[:HDRLEN] + plain
    out = out[:h["flen"]]
    open(dst, "wb").write(out)
    print(f"wrote {dst} ({len(out)} bytes)")


def cmd_encrypt(src, dst):
    buf = open(src, "rb").read()
    h = parse_header(buf)
    if h["magic"] not in (b"2RDH", b"HDR2", b"4RDH"):
        sys.exit("الصورة المدخلة مش tclinux.trx (2RDH)")
    plain = buf[HDRLEN:h["flen"]]
    pad = 16 - (len(plain) % 16)  # D-Link: أصفار + آخر بايت = عدد الحشو
    padded = plain + b"\x00" * (pad - 1) + bytes([pad])
    hdr = bytearray(buf[:HDRLEN])
    hdr[0:4] = b"4RDH"
    struct.pack_into(">L", hdr, 0x08, h["flen"])
    struct.pack_into(">L", hdr, 0x0C, jamcrc(plain) ^ CRC_XOR)
    open(dst, "wb").write(bytes(hdr) + aes_cbc(padded, False))
    print(f"wrote {dst} ({len(hdr) + len(padded)} bytes), "
          f"crc {jamcrc(plain) ^ CRC_XOR:#010x}")


_SBOX = bytes.fromhex(
    "637c777bf26b6fc53001672bfed7ab76ca82c97dfa5947f0add4a2af9ca472c0"
    "b7fd9326363ff7cc34a5e5f171d8311504c723c31896059a071280e2eb27b275"
    "09832c1a1b6e5aa0523bd6b329e32f8453d100ed20fcb15b6acbbe394a4c58cf"
    "d0efaafb434d338545f9027f503c9fa851a3408f929d38f5bcb6da2110fff3d2"
    "cd0c13ec5f974417c4a77e3d645d197360814fdc222a908846eeb814de5e0bdb"
    "e0323a0a4906245cc2d3ac629195e479e7c8376d8dd54ea96c56f4ea657aae08"
    "ba78252e1ca6b4c6e8dd741f4bbd8b8a703eb5664803f60e613557b986c11d9e"
    "e1f8981169d98e949b1e87e9ce5528df8ca1890dbfe6426841992d0fb054bb16"
)

_INV_SBOX = bytes.fromhex(
    "52096ad53036a538bf40a39e81f3d7fb7ce339829b2fff87348e4344c4dee9cb"
    "547b9432a6c2233dee4c950b42fac34e082ea16628d924b2765ba2496d8bd125"
    "72f8f66486689816d4a45ccc5d65b6926c704850fdedb9da5e154657a78d9d84"
    "90d8ab008cbcd30af7e45805b8b34506d02c1e8fca3f0f02c1afbd0301138a6b"
    "3a9111414f67dcea97f2cfcef0b4e67396ac7422e7ad3585e2f937e81c75df6e"
    "47f11a711d29c5896fb7620eaa18be1bfc563e4bc6d279209adbc0fe78cd5af4"
    "1fdda8338807c731b11210592780ec5f60517fa919b54a0d2de57a9f93c99cef"
    "a0e03b4dae2af5b0c8ebbb3c83539961172b047eba77d626e169146355210c7d"
)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd = sys.argv[1]
    if cmd == "info":
        cmd_info(sys.argv[2])
    elif cmd == "decrypt":
        cmd_decrypt(sys.argv[2], sys.argv[3])
    elif cmd == "encrypt":
        cmd_encrypt(sys.argv[2], sys.argv[3])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
