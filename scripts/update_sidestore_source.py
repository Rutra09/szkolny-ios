#!/usr/bin/env python3
"""Updates apps.json (SideStore / AltStore 2.0 source) with the newly built IPA metadata."""

import argparse
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, help="Path to apps.json")
    parser.add_argument("--ipa", required=True, help="Path to built .ipa file")
    parser.add_argument("--version", required=True, help="MARKETING_VERSION (e.g. 1.2.0)")
    parser.add_argument("--build", required=True, help="CURRENT_PROJECT_VERSION (e.g. 4)")
    parser.add_argument("--download-url", required=True, help="Public HTTPS download URL for the .ipa")
    parser.add_argument("--min-os", default="17.0", help="Minimum iOS version")
    parser.add_argument("--notes", required=True, help="Release changelog text")
    args = parser.parse_args()

    source_path = Path(args.source)
    ipa_path = Path(args.ipa)

    data = json.loads(source_path.read_text(encoding="utf-8"))
    size = ipa_path.stat().st_size
    digest = sha256_file(ipa_path)
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    app = data["apps"][0]
    app["version"] = args.version
    app["versionDate"] = now_iso
    app["versionDescription"] = args.notes
    app["downloadURL"] = args.download_url
    app["size"] = size

    new_entry = {
        "version": args.version,
        "buildVersion": str(args.build),
        "date": now_iso,
        "localizedDescription": args.notes,
        "downloadURL": args.download_url,
        "size": size,
        "sha256": digest,
        "minOSVersion": args.min_os,
    }

    versions = [
        v for v in app.get("versions", [])
        if not (v.get("version") == args.version and str(v.get("buildVersion", "")) == str(args.build))
    ]
    versions.insert(0, new_entry)
    app["versions"] = versions

    slug = args.version.replace(".", "-")
    news_id = f"szkolny-ios-release-{slug}"
    news_item = {
        "title": f"Szkolny.eu {args.version}",
        "identifier": news_id,
        "caption": args.notes,
        "date": now_iso,
        "tintColor": "#00538C",
        "notify": True,
        "appID": app["bundleIdentifier"],
    }
    news = [n for n in data.get("news", []) if n.get("identifier") != news_id]
    news.insert(0, news_item)
    data["news"] = news[:10]

    source_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {source_path}: version={args.version} ({args.build}), size={size}, sha256={digest}")


if __name__ == "__main__":
    main()
