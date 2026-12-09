#!/usr/bin/env python3
# Regenerates cities.json from phone.dat.
# Data: EeeMt/phone-number-geo 1.0.10-202502 (MIT), upstream pangongzi/phone (2025-02).
# Usage: python3 tool/generate_phone_cities.py --dat phone.dat --version 202502 --out android/app/src/main/assets/phone_location/cities.json
import argparse
import json
import struct

PROVINCE_ORDER = [
    "北京", "天津", "河北", "山西", "内蒙古", "辽宁", "吉林", "黑龙江",
    "上海", "江苏", "浙江", "安徽", "福建", "江西", "山东", "河南",
    "湖北", "湖南", "广东", "广西", "海南", "重庆", "四川", "贵州",
    "云南", "西藏", "陕西", "甘肃", "青海", "宁夏", "新疆",
]


def read_cities(dat_path):
    data = open(dat_path, "rb").read()
    index_offset = struct.unpack_from("<I", data, 4)[0]
    entries = (len(data) - index_offset) // 9
    seen_offsets = set()
    cities = {}
    for i in range(entries):
        _, record_offset, _ = struct.unpack_from("<IIB", data, index_offset + i * 9)
        if record_offset in seen_offsets:
            continue
        seen_offsets.add(record_offset)
        end = data.index(b"\0", record_offset)
        parts = data[record_offset:end].decode("utf-8", "replace").split("|")
        if len(parts) < 4:
            continue
        province, city, _, area_code = parts[:4]
        if province not in PROVINCE_ORDER or not city or not area_code:
            continue
        area_codes = cities.setdefault((province, city), set())
        area_codes.add(area_code)
    return cities


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dat", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--version", default="202502")
    parser.add_argument("--updated", default="2025-02")
    args = parser.parse_args()

    cities = read_cities(args.dat)
    order = {name: i for i, name in enumerate(PROVINCE_ORDER)}
    items = []
    for (province, city), area_codes in sorted(
        cities.items(), key=lambda item: (order[item[0][0]], item[0][1])
    ):
        items.append({
            "id": f"{province}|{city}",
            "province": province,
            "city": city,
            "areaCodes": sorted(area_codes),
        })

    payload = {
        "version": args.version,
        "updated": args.updated,
        "source": "EeeMt/phone-number-geo",
        "sourceUrl": "https://github.com/EeeMt/phone-number-geo",
        "license": "MIT",
        "cities": items,
    }
    with open(args.out, "w", encoding="utf-8") as output:
        json.dump(payload, output, ensure_ascii=False, separators=(",", ":"))
        output.write("\n")
    print(f"wrote {len(items)} cities to {args.out}")


if __name__ == "__main__":
    main()
