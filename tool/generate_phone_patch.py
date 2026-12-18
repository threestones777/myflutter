#!/usr/bin/env python3
"""Generates phone_location/patch.dat (same binary format as phone.dat) with
mobile segments that are missing from the bundled pangongzi/phone database.

Source: chahaoba.com 7-digit segment pages (public segment listings), crawled
per 6-digit prefix. Records whose prefix already exists in phone.dat are
skipped — the patch is only a fallback for lookups that miss.

Record strings use "province|city||" (zip/area unknown for patched segments).

Usage: python3 tool/generate_phone_patch.py
"""

import argparse
import concurrent.futures
import re
import ssl
import struct
import sys
import time
import urllib.request

# macOS Python ships without a CA bundle; the data is public reference data,
# so certificate verification is relaxed for the crawler only. Python 3.14
# removed ssl.create_unverified_context(), hence the private fallback.
SSL_CONTEXT = ssl._create_unverified_context()

FIVE_DIGIT_RE = re.compile(r'href="/(1\d{5})"')
ROW_RE = re.compile(
    r"(1\d{6})\s*，归属省份地区：\s*(.+?)\s*、\s*(.+?)\s*，电信运营商：\s*(.+?)\s*，手机卡类型"
)

CARRIERS = [
    ("移动", 1),
    ("联通", 2),
    ("电信", 3),
    ("广电", 7),
]


def fetch(url, retries=3):
    for attempt in range(retries):
        try:
            request = urllib.request.Request(
                url,
                headers={"User-Agent": "Mozilla/5.0 (segment-patch-generator)"},
            )
            with urllib.request.urlopen(request, timeout=20, context=SSL_CONTEXT) as response:
                return response.read().decode("utf-8", "replace")
        except Exception:
            if attempt == retries - 1:
                return None
            time.sleep(1.5 * (attempt + 1))


def strip_tags(html):
    html = re.sub(r"<script.*?</script>", "", html, flags=re.S)
    html = re.sub(r"<style.*?</style>", "", html, flags=re.S)
    html = re.sub(r"<[^>]+>", " ", html)
    return re.sub(r"\s+", " ", html)


def load_db_prefixes(dat_path):
    data = open(dat_path, "rb").read()
    index_start = struct.unpack_from("<i", data, 4)[0]
    count = (len(data) - index_start) // 9
    prefixes = set()
    for i in range(count):
        prefix = struct.unpack_from("<i", data, index_start + i * 9)[0]
        prefixes.add(f"{prefix:07d}")
    return prefixes


def carrier_code(name):
    if "虚拟" in name:
        return None
    for key, code in CARRIERS:
        if key in name:
            return code
    return None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--dat",
        default="android/app/src/main/assets/phone_location/phone.dat",
    )
    parser.add_argument(
        "--out",
        default="android/app/src/main/assets/phone_location/patch.dat",
    )
    parser.add_argument("--workers", type=int, default=2)
    args = parser.parse_args()

    db_prefixes = load_db_prefixes(args.dat)
    db_six = {p[:6] for p in db_prefixes}
    print(f"phone.dat: {len(db_prefixes)} prefixes", file=sys.stderr)

    # 1. Crawl every 5-digit prefix page (1300-1999) to learn which 6-digit
    #    prefixes exist in reality.
    five_pages = [f"{prefix}{digit:01d}" for prefix in range(130, 200) for digit in range(10)]

    def crawl_five(five):
        time.sleep(0.15)
        html = fetch(f"https://www.chahaoba.com/{five}")
        if html is None:
            return five, set()
        return five, set(FIVE_DIGIT_RE.findall(html))

    real_six = set()
    failed_five = []
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        for five, sixes in pool.map(crawl_five, five_pages):
            if not sixes:
                failed_five.append(five)
            real_six.update(sixes)
    print(
        f"5-digit pages: {len(five_pages) - len(failed_five)} ok, "
        f"{len(failed_five)} failed, {len(real_six)} real 6-digit prefixes",
        file=sys.stderr,
    )

    # 2. Fetch 6-digit pages only where the database may be incomplete:
    #    fully missing 6-digit prefixes, or prefixes with partial coverage.
    interesting = []
    for six in sorted(real_six):
        children = {six + str(d) for d in range(10)}
        missing = children - db_prefixes
        if missing and (six not in db_six or len(missing) < 10):
            interesting.append(six)

    def crawl_six(six):
        time.sleep(0.15)
        html = fetch(f"https://www.chahaoba.com/{six}")
        if html is None:
            return six, []
        rows = []
        for match in ROW_RE.finditer(strip_tags(html)):
            number, first, second, carrier = match.groups()
            rows.append((number, first.strip(), second.strip(), carrier.strip()))
        return six, rows

    patches = {}
    failed_six = []
    done = 0
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        for six, rows in pool.map(crawl_six, interesting):
            done += 1
            if done % 200 == 0:
                print(f"  6-digit pages: {done}/{len(interesting)}", file=sys.stderr)
            if not rows:
                failed_six.append(six)
                continue
            for number, first, second, carrier in rows:
                if number in db_prefixes:
                    continue
                code = carrier_code(carrier)
                if code is None or not first or not second:
                    continue
                # chahaoba lists "city、province" in that order.
                city, province = first, second
                patches[number] = (province, city, code)

    print(
        f"6-digit pages: {len(interesting) - len(failed_six)} ok, "
        f"{len(failed_six)} failed, {len(patches)} patch prefixes",
        file=sys.stderr,
    )
    if not patches:
        print("nothing to patch", file=sys.stderr)
        return

    # 3. Write patch.dat using the exact phone.dat binary layout.
    version = int(time.strftime("%Y%m"))  # e.g. 202612
    records = {}
    index = []
    body = bytearray()
    for number in sorted(patches):
        province, city, code = patches[number]
        text = f"{province}|{city}||".encode("utf-8") + b"\0"
        key = bytes(text)
        offset = records.get(key)
        if offset is None:
            offset = 8 + len(body)
            records[key] = offset
            body += text
        index.append((int(number), offset, code))
    index_start = 8 + len(body)
    with open(args.out, "wb") as out:
        out.write(struct.pack("<ii", version, index_start))
        out.write(body)
        for prefix, offset, code in sorted(index):
            out.write(struct.pack("<iiB", prefix, offset, code))
    print(
        f"wrote {args.out}: version={version}, {len(index)} prefixes, "
        f"{len(records)} unique records",
        file=sys.stderr,
    )


if __name__ == "__main__":
    main()
