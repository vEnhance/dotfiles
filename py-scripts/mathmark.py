#!/usr/bin/python3
"""Thin wrapper around markdown_it that doesn't break math.
Used by mutt, otis, wall-announce.
"""

import re
import sys
from pathlib import Path

from markdown_it import MarkdownIt
from markdown_it.common.utils import escapeHtml
from markdown_it.rules_core import StateCore
from mdit_py_plugins.deflist import deflist_plugin
from mdit_py_plugins.dollarmath import dollarmath_plugin
from mdit_py_plugins.footnote import footnote_plugin

_SMARTY_SUBS = (
    (re.compile(r"---"), "\u2014"),
    (re.compile(r"--"), "\u2013"),
    (re.compile(r"\.\.\."), "\u2026"),
)


def _smart_punctuation(state: StateCore) -> None:
    """Dashes and ellipses only, like Python-Markdown's smarty.

    The stock "replacements" rule also turns (c) into a copyright sign,
    which wrecks problem parts labelled (a), (b), (c).
    """
    for block in state.tokens:
        if block.type != "inline" or not block.children:
            continue
        in_autolink = False
        for token in block.children:
            if token.type == "link_open" and token.info == "auto":
                in_autolink = True
            elif token.type == "link_close" and token.info == "auto":
                in_autolink = False
            elif token.type == "text" and not in_autolink:
                for pattern, repl in _SMARTY_SUBS:
                    token.content = pattern.sub(repl, token.content)


def _keep_tex(content: str, opts: dict) -> str:
    """Pass math through verbatim (protected from emphasis parsing) for MathJax."""
    tex = escapeHtml(content)
    return f"\\[{tex}\\]" if opts["display_mode"] else f"${tex}$"


_md = (
    MarkdownIt("commonmark", {"html": True, "typographer": True})
    .enable(["table", "strikethrough", "smartquotes"])
    .use(footnote_plugin)
    .use(deflist_plugin)
    .use(dollarmath_plugin, allow_space=False, allow_digits=False, renderer=_keep_tex)
)
_md.core.ruler.before("smartquotes", "smart_punctuation", _smart_punctuation)


def to_html(text: str) -> str:
    return _md.render(text)


if __name__ == "__main__":
    text = Path(sys.argv[1]).read_text() if len(sys.argv) > 1 else sys.stdin.read()
    sys.stdout.write(to_html(text))
