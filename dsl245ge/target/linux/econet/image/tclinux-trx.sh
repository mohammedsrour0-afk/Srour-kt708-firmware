#!/bin/sh
# SPDX-License-Identifier: GPL-2.0

set -e

# Maximum kernel size
# NOTE: We ff-pad the kernel and specify the fully padded length as the kernel
#       size in the TRX header. This works around a bug wherein the bootloader
#       reads the kernel length from the kernel in slot A, when it is booting
#       slot B. By including the padding in the length, the kernel length is
#       always the same, and the LZMA decompressor stops when it's done anyway.
#       See: https://econet-linux.pkt.wiki/en/bootloader#a-length-bug
#
# D-Link DSL-245GE: the vendor image keeps the kernel unpadded and the bootloader
# reads the kernel length from slot A even when booting slot B, so both slots
# must report the SAME length. Stock slot A kernel length is 0x3e60ee (4,087,022),
# which is also where rootfs starts in the vendor's own mtd table. Padding to
# exactly that value keeps slot B bootable and puts rootfs at the stock offset.
# Our kernel is ~3.37 MB, so there is ~700 KB of headroom (the check below fails
# the build if it is ever exceeded).
#
# Rootfs must start on a 128 KiB erase-block boundary or mtdsplit_squashfs
# refuses to split it and no rootfs_data/overlay is ever created.
# tclinux base 0x80000 is already aligned, so header(0x100)+kernel must be
# 0x3e0000: kernel_len = 0x3dff00, rootfs at flash 0x460000.
# Still well under the stock kernel length (0x3e5fee), so slot B stays safe.
PAD_ROOTFS_OFFSET_TO=$((0x3E0000))

# Constant
HDRLEN=256

die() {
    echo "$1" >&2
    exit 1
}

usage() {
    cat >&2 <<EOF
SYNTAX: $0 --kernel <file> --rootfs <file> --version <string> [options]

Options:
  --kernel   Path to kernel lzma file (required)
  --rootfs   Path to rootfs squashfs file
  --version  Version string, max 31 chars (required)
  --endian   Endianness: 'be' for big endian, 'le' for little endian (default: be)
  --model    Model/platform name, max 31 chars (default: empty)
  --loadaddr Address the bootloader decompresses the kernel to
             (default: 0x80020000)
EOF
    exit 1
}

# Defaults
kernel=""
rootfs=""
version=""
endian="be"
model=""
loadaddr="0x80020000"

# Parse named arguments
while [ $# -gt 0 ]; do
    case "$1" in
        --kernel)
            kernel="$2"
            shift 2
            ;;
        --rootfs)
            rootfs="$2"
            shift 2
            ;;
        --version)
            version="$2"
            shift 2
            ;;
        --endian)
            endian="$2"
            shift 2
            ;;
        --model)
            model="$2"
            shift 2
            ;;
        --loadaddr)
            loadaddr="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            die "Unknown option: $1"
            ;;
    esac
done

# Validate required arguments
[ -n "$kernel" ] || die "Missing required argument: --kernel"
[ -n "$version" ] || die "Missing required argument: --version"

# Validate endianness
case "$endian" in
    be|BE) endian="be" ;;
    le|LE) endian="le" ;;
    *) die "Invalid endianness: $endian (must be 'be' or 'le')" ;;
esac

[ -f "$kernel" ] || die "Kernel file not found: $kernel"
[ -z "$rootfs" ] || [ -f "$rootfs" ] || die "Rootfs file not found: $rootfs"
[ "$(echo "$version" | wc -c)" -lt 32 ] || die "Version string too long: $version"
[ -z "$model" ] || [ "$(printf '%s' "$model" | wc -c)" -lt 32 ] || die "Model string too long: $model"

kernel_len=$(stat -c '%s' "$kernel")
header_plus_kernel_len=$(($HDRLEN + $kernel_len))
rootfs_len=0
if [ -f "$rootfs" ]; then
    rootfs_len=$(stat -c '%s' "$rootfs")
fi

[ "$PAD_ROOTFS_OFFSET_TO" -gt "$header_plus_kernel_len" ] || die "kernel is too large"

padding_len=$(($PAD_ROOTFS_OFFSET_TO - $header_plus_kernel_len))

echo "endian: $endian" >&2
echo "padding_len: $padding_len" >&2

padded_kernel_len=$(($padding_len + $kernel_len))

total_len=$(($PAD_ROOTFS_OFFSET_TO + $rootfs_len))

echo "total_len: $total_len" >&2

padding() {
    head -c $padding_len /dev/zero | tr '\0' '\377'
}

to_hex() {
    hexdump -v -e '1/1 "%02x"'
}

from_hex() {
    perl -pe 's/\s+//g; s/(..)/chr(hex($1))/ge'
}

# Output a 32-bit value in hex with correct endianness
# Usage: hex32 <value>
hex32() {
    val=$(printf '%08x' "$1")
    if [ "$endian" = "le" ]; then
        # Swap bytes for little endian: AABBCCDD -> DDCCBBAA
        echo "$val" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/'
    else
        echo "$val"
    fi
}

trx_crc32() {
    tmpfile=$(mktemp)
    cat "$kernel" > "$tmpfile"
    padding >> "$tmpfile"
    if [ -f "$rootfs" ]; then
        cat "$rootfs" >> "$tmpfile"
    fi
    # CRC-32/JAMCRC of the concatenated payload, computed in python3
    # (upstream calls the zytrx host tool here, which is not in the tree)
    crc=$(python3 -c 'import binascii,sys
d=open(sys.argv[1],"rb").read()
print("%08x" % (binascii.crc32(d) ^ 0xFFFFFFFF))' "$tmpfile")
    rm "$tmpfile" >/dev/null
    echo "$crc"
}

tclinux_trx_hdr() {
    # TRX header magic: "2RDH" for big endian, "HDR2" for little endian
    if [ "$endian" = "le" ]; then
        printf 'HDR2' | to_hex
    else
        printf '2RDH' | to_hex
    fi

    # Length of the header
    hex32 "$HDRLEN"

    # Length of header + content
    hex32 "$total_len"

    # crc32 of the content
    trx_crc32

    # version
    echo "$version" | to_hex
    head -c "$((32 - $(echo "$version" | wc -c)))" /dev/zero | to_hex

    # customer version
    head -c 32 /dev/zero | to_hex

    # kernel length
    hex32 "$padded_kernel_len"

    # rootfs length
    hex32 "$rootfs_len"

    # romfile length (0)
    hex32 0

    # model (32 bytes, zero-padded)
    if [ -n "$model" ]; then
        printf '%s' "$model" | to_hex
        head -c "$((32 - $(printf '%s' "$model" | wc -c)))" /dev/zero | to_hex
    else
        head -c 32 /dev/zero | to_hex
    fi

    # Address the bootloader decompresses to. Note that some bootloaders
    # read this field from the image in slot A even when booting slot B,
    # so both slots need the same value.
    hex32 "$loadaddr"

    # "reserved" 128 bytes of zeros
    head -c 128 /dev/zero | to_hex
}

tclinux_trx_hdr | from_hex
cat "$kernel"
padding
if [ -f "$rootfs" ]; then
    cat "$rootfs"
fi
