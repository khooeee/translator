#!/usr/bin/env python3
"""Validate the app language catalog against the Simulator build's extracted strings."""
import json
import pathlib
import re
import sys

CATALOG = pathlib.Path("App/Sources/Localizable.xcstrings")
SOURCES = pathlib.Path("App/Sources")
# The localization folders shipped for Settings → App Language.
LANGUAGES = {
    "ar", "cs", "da", "de", "el", "en", "es", "fa", "fi", "fil", "fr", "hi", "hu", "id", "it",
    "ja", "ko", "mk", "ms", "nl", "pl", "pt", "ro", "ru", "sv", "th", "tr", "vi", "zh-HK", "zh-Hans",
}


def used_keys(derived_data):
    keys = set()
    for path in pathlib.Path(derived_data).glob("Build/Intermediates.noindex/Translator.build/**/*.stringsdata"):
        data = json.loads(path.read_text())
        # Skip leftovers from deleted or renamed files.
        if not pathlib.Path(data.get("source", "")).exists():
            continue
        keys.update(entry["key"] for entry in data["tables"].get("Localizable", []))
    return keys


def missing_bundle():
    pattern = re.compile(r"String\(localized:(?:(?!bundle: \.appLanguage).)*$")
    return [
        f"{path}:{number}"
        for path in sorted(SOURCES.rglob("*.swift"))
        for number, line in enumerate(path.read_text().splitlines(), 1)
        if pattern.search(line) and "///" not in line
    ]


def translation_errors(key, language, entry):
    plural = entry.get("variations", {}).get("plural")
    if plural is not None and "other" not in plural:
        yield f"{language}: missing fallback plural for {key!r}"
    for category, item in (plural or {"other": entry}).items():
        unit = item.get("stringUnit", {})
        value = unit.get("value", "")
        if unit.get("state") != "translated" or not value.strip():
            yield f"{language}: incomplete translation for {key!r} ({category})"
            continue
        # Arabic may spell out one and two instead of interpolating a number.
        if language == "ar" and category in ("one", "two") and "%lld" in key and "%" not in value:
            continue
        if arguments(key) != arguments(value):
            yield f"{language}: format mismatch for {key!r} ({category}): {value!r}"


def arguments(text):
    # A translated phrase may reorder arguments using positional specifiers.
    matches = re.findall(r"%(?:(\d+)\$)?(lld|@)", text)
    return sorted((int(index or i), kind) for i, (index, kind) in enumerate(matches, 1))


def main():
    strings = json.loads(CATALOG.read_text())["strings"]
    problems = [f"{place}: String(localized:) without bundle: .appLanguage" for place in missing_bundle()]
    used = used_keys(sys.argv[1])
    if not used:
        problems.append("no phrases were extracted; is SWIFT_EMIT_LOC_STRINGS on?")
    for key in sorted(used):
        localizations = strings.get(key, {}).get("localizations", {})
        # English uses the source phrase itself except when plural forms are needed.
        required = LANGUAGES if "%lld" in key else LANGUAGES - {"en"}
        missing = sorted(required - set(localizations))
        if key not in strings:
            problems.append(f"not in the catalog: {key!r}")
        elif missing:
            problems.append(f"no {', '.join(missing)} for {key!r}")
        for language, entry in localizations.items():
            problems.extend(translation_errors(key, language, entry))
    for problem in problems:
        print(problem)
    if problems:
        print("Check the app language lookups and App/Sources/Localizable.xcstrings.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
