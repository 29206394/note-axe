#!/usr/bin/env python3
"""NppX 冒烟测试：验证核心编辑器功能（通过 Scintilla 消息直测，不依赖 UI）

测试项：
1. 文本设置/读取
2. lexer 挂载（cpp/python 等真实注册名）
3. 查找（SearchInTarget）
4. 替换（ReplaceTarget）
5. 行号/行列信息
"""
import ctypes
import ctypes.util
import os

# 加载内核静态库（通过编译一个测试程序更直接，这里用 ctypes 加载 dylib 不可行——
# 静态库无法 ctypes 加载。改为：直接跑一个集成测试编译。此文件留作记录。
print("冒烟测试说明：静态库需编译测试程序验证，见 smoke_test.cpp")
