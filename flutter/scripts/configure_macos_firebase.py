"""Create local Flutter build settings from a Firebase Apple app plist."""

import argparse
import json
import plistlib
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plist", type=Path, help="Downloaded GoogleService-Info.plist")
    args = parser.parse_args()
    try:
        with args.plist.expanduser().open("rb") as source:
            config = plistlib.load(source)
    except (OSError, ValueError, plistlib.InvalidFileException):
        parser.error("Could not read the Firebase plist.")

    if not isinstance(config, dict) or (
        config.get("PROJECT_ID") != "dia-frontend"
        or config.get("BUNDLE_ID") != "com.dietograms.dietograms"
    ):
        parser.error("Download the plist for dia-frontend and com.dietograms.dietograms.")

    api_key = config.get("API_KEY")
    app_id = config.get("GOOGLE_APP_ID")
    if not isinstance(api_key, str) or not api_key or not isinstance(app_id, str) or ":ios:" not in app_id:
        parser.error("The plist is missing the Apple Firebase app ID or API key.")

    output = Path(__file__).resolve().parent.parent / "firebase.macos.local.json"
    output.write_text(
        json.dumps({"DIA_FIREBASE_API_KEY": api_key, "DIA_FIREBASE_APP_ID": app_id}, indent=2)
        + "\n",
        encoding="utf-8",
    )
    print(f"Saved {output.name}.")


if __name__ == "__main__":
    main()
