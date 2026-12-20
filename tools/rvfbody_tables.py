import re


def sorted_table(text):
    """The GUID table with its entries in path order, so the item generators can run in any order."""
    blocks = re.findall(r"    <files>\n        <path>([^<]*)</path>\n        <guid>[^<]*</guid>\n    </files>\n", text)
    whole = re.findall(r"    <files>\n        <path>[^<]*</path>\n        <guid>[^<]*</guid>\n    </files>\n", text)
    head = text[:text.index("    <files>")]
    return head + "".join(b for _, b in sorted(zip(blocks, whole))) + "</fileGuidTable>\n"
