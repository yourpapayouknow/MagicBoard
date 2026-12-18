# Third-party input resources

MagicBoard bundles LibrimeKit/librime and official Rime input resources.

- LibrimeKit and librime: BSD 3-Clause.
- Rime prelude, luna-pinyin, double-pinyin, essay, and stroke data: GPL-3.0.
- OpenCC conversion data: Apache-2.0.

The pinned source revisions and download procedure are recorded in
`scripts/vendor-rime-resources.zsh`. Resource license texts are included in
the `Licenses` directory; binary framework notices are provided by
LibrimeKit's `THIRD_PARTY_LICENSES.md`.

## Chinese emoji candidate lexicon

`opencc/magicboard_emoji.tsv` adapts the word and category mappings from
[Rime Emoji](https://github.com/rime/rime-emoji/tree/afd6d297cd2c75feb5c389d79ea9768a2b22295b/opencc)
(LGPL-3.0), preserving Traditional Chinese keys and adding Simplified Chinese
aliases through OpenCC
[TSCharacters](https://github.com/BYVoid/OpenCC/blob/master/data/dictionary/TSCharacters.txt)
and [TSPhrases](https://github.com/BYVoid/OpenCC/blob/master/data/dictionary/TSPhrases.txt)
(Apache-2.0). Gaps are filled from Unicode CLDR 43
[Chinese annotations](https://github.com/unicode-org/cldr/blob/release-43/common/annotations/zh.xml)
and [derived names](https://github.com/unicode-org/cldr/blob/release-43/common/annotationsDerived/zh.xml)
(Unicode-DFS-2016). Names take priority over supplemental keywords; each exact key
keeps at most three distinct suggestions. Single-character and non-Chinese keys
are excluded to avoid clutter. Variants are canonicalized against [Unicode Emoji
15.0](https://www.unicode.org/Public/emoji/15.0/emoji-test.txt) for iOS 16.4-era
compatibility. The exact sequences newly added in Emoji 15.0 are hidden on
iOS 16.0–16.3; iOS 16.4 and later retain the full table. The license texts
are in `Licenses/`.

Rime's current scheme still generates and selects the Chinese candidates.
MagicBoard looks up the resulting exact words without redeploying the precompiled
schemas. The system font renders all glyphs; no Apple artwork or internal
keyboard dictionary is included.
