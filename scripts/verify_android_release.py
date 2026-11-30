"""Check the reflected WorkManager Room constructor in an optimized APK.

Usage: python scripts/verify_android_release.py path/to/app-release.apk
This catches the Ads SDK/AGP release-only startup failure before distribution.
"""
import struct
import sys
import zipfile


def check_dex(data):
    def word(offset):
        return struct.unpack_from('<I', data, offset)[0]

    def uleb(offset):
        value = shift = 0
        while True:
            byte = data[offset]
            offset += 1
            value |= (byte & 127) << shift
            shift += 7
            if byte < 128:
                return value, offset

    strings = []
    for index in range(word(56)):
        offset = word(word(60) + index * 4)
        _, offset = uleb(offset)
        strings.append(data[offset:data.index(b'\0', offset)].decode('utf-8', errors='replace'))
    types = [strings[word(word(68) + index * 4)] for index in range(word(64))]
    for index in range(word(96)):
        offset = word(100) + index * 32
        if types[word(offset)] != 'Landroidx/work/impl/WorkDatabase_Impl;':
            continue
        cursor = word(offset + 24)
        if not cursor:
            return False
        counts = []
        for _ in range(4):
            count, cursor = uleb(cursor)
            counts.append(count)
        for _ in range(counts[0] + counts[1]):
            _, cursor = uleb(cursor)
            _, cursor = uleb(cursor)
        method_index = 0
        for _ in range(counts[2]):
            delta, cursor = uleb(cursor)
            method_index += delta
            access, cursor = uleb(cursor)
            _, cursor = uleb(cursor)
            method = word(92) + method_index * 8
            proto = struct.unpack_from('<H', data, method + 2)[0]
            parameters = word(word(76) + proto * 12 + 8)
            if strings[word(method + 4)] == '<init>' and access & 1 and parameters == 0:
                return True
        return False
    return None


def verify(path):
    with zipfile.ZipFile(path) as archive:
        for name in archive.namelist():
            if name.endswith('.dex'):
                result = check_dex(archive.read(name))
                if result is not None:
                    if not result:
                        raise RuntimeError('WorkDatabase_Impl public no-argument constructor was stripped; APK would crash at startup.')
                    print('Verified release APK: reflected WorkManager database constructor is retained')
                    return
    raise RuntimeError('WorkDatabase_Impl is missing from the APK')


if __name__ == '__main__':
    verify(sys.argv[1])
