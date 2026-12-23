#!/usr/bin/env python3
"""在重编 lime 之前修正上游 lime / openal-soft 在 MSVC 17.14 上的两个问题。

1) lime 自带的 OpenAL Soft 用 C++20 ranges，而 hxcpp 给 native-toolkit-* 文件组的默认标准是 C++14/17，
   MSVC 直接报 C2061（std::remove_cvref_t 找不到）。给这些文件组显式指定 cxx_standard=20。
2) alc.cpp 里 `vec | views::transform(成员指针) | views::join` 的组合 MSVC 无法推导，
   报 C3889（no matching call operator）。等价改写成显式双层循环，语义不变。
"""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".haxelib/lime/git")

# 1) native-toolkit 文件组统一 C++20
pat = re.compile(r'<files id="(native-toolkit-[a-z0-9\-]+)">')
count = 0
for xml in (root / "project" / "lib").glob("*.xml"):
    text = xml.read_text(encoding="utf-8")
    new, n = pat.subn(lambda m: f'<files id="{m.group(1)}" cxx_standard="20">', text)
    if n:
        xml.write_text(new, encoding="utf-8")
        count += n
print(f"[patch-lime] native-toolkit 文件组标记 cxx_standard=20：{count} 处")

# 2) alc.cpp 的 views 管道
alc = root / "project" / "lib" / "openal" / "alc" / "alc.cpp"
if not alc.exists():
    print("[patch-lime] 未找到 alc.cpp（子模块未初始化？）")
    sys.exit(1)

text = alc.read_text(encoding="utf-8")
old = """        std::ranges::for_each(context->mEffectSlotClusters
            | std::views::transform(&ContextBase::EffectSlotCluster::operator*)
            | std::views::join, [](EffectSlotBase &slot)
        {
            slot.mWetBuffer.clear();
            slot.mWetBuffer.shrink_to_fit();
            slot.Wet.Buffer = {};
        });"""
new = """        /* [patch-lime] MSVC 无法推导 transform(成员指针) | join，改写为显式循环 */
        for (auto const &clusterptr : context->mEffectSlotClusters)
        {
            for (auto &slot : *clusterptr)
            {
                slot.mWetBuffer.clear();
                slot.mWetBuffer.shrink_to_fit();
                slot.Wet.Buffer = {};
            }
        }"""
if old in text:
    text = text.replace(old, new)
    alc.write_text(text, encoding="utf-8")
    print("[patch-lime] alc.cpp ranges 管道已改写")
else:
    print("[patch-lime] alc.cpp 未匹配到目标片段（上游可能已修），跳过")
