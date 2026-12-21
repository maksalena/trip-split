"""Adds/updates plural rules in Localizable.stringsdict. Usage: python3 scripts/add_plurals.py (edit PLURALS below)."""
import plistlib
import sys

def add(lang, forms):
    path = f"App/Resources/{lang}.lproj/Localizable.stringsdict"
    data = plistlib.load(open(path, "rb"))
    for key, rules in forms.items():
        entry = {"NSStringLocalizedFormatKey": "%#@value@",
                 "value": {"NSStringFormatSpecTypeKey": "NSStringPluralRuleType", "NSStringFormatValueTypeKey": "d"}}
        entry["value"].update(rules)
        data[key] = entry
    plistlib.dump(data, open(path, "wb"))

if __name__ == "__main__":
    import json
    add(sys.argv[1], json.loads(sys.argv[2]))
