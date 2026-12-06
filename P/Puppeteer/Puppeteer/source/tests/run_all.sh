#!/bin/sh
set -eu
LUA=${1:-lua}
"$LUA" tests/test_stage1.lua
"$LUA" tests/test_stage2.lua
"$LUA" tests/test_stage3.lua
"$LUA" tests/test_stage4.lua
"$LUA" tests/test_stage5.lua
"$LUA" tests/test_stage6.lua
find . -name '*.lua' -not -path './.git/*' -exec "$LUA" tests/parse.lua '{}' +
echo 'PASS: all Lua files parse under the selected interpreter'
