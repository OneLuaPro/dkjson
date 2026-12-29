# dkjson
This is a copy of David Heiko Kolf's `dkjson` lua module in version 2.11 available at [https://dkolf.de/dkjson-lua/](https://dkolf.de/dkjson-lua/) with the changes listed below. The CMake infrastructure is tailored for OneLuaPro.

## Changes

`src/dkjson.lua` differs from the original version 2.11 in these points:

- A field `n` with a number is only taken as the length of an array if the table is not marked as an object (`__jsontype = "object"`, which `json.decode` sets for every object) and if the number is an integer of at least 0. The original turns `{"n":3}` into `[null,null,null]` when it is decoded and encoded again, `{"n":2.5}` into invalid JSON, and fills the memory with `{"n":1e400}`.
- An object whose `__tojson` function failed can be encoded again. With the option `exception` the original reports `reference cycle` for its next occurrence.
- After an error `json.encode` leaves no incomplete result in the table `state`. The next call with the same table returned `true` instead of the text.
- `json.decode` with a position behind the end of the string returns `nil`, a position and a message like the versions before 2.9, instead of raising an error.

A table without a metatable is still encoded as an array if its only field is `n` with such a number: `{n = 3}` gives `[null,null,null]`. To get an object, set a metatable with `__jsontype = "object"`.

When a new version of the original is taken over, these changes have to be checked and applied again. The tests in `test/regression.lua` fail without them:

```
lua test/regression.lua
```

The argument `installed` tests the installed module instead of `src/dkjson.lua`.

## Documentation

CMake creates `dkjson.html` with [pandoc](https://pandoc.org/). `doc/dkjson.md.in` is written for OneLuaPro, `doc/readme.md` is the unmodified documentation from the archive of the original. The filter `doc/dkjson.lua` joins both and stops the build if a function is not documented or a link is dead.

For a new version of the original, replace `src/dkjson.lua` and `doc/readme.md` with the files of the archive, for example from [LuaRocks](https://luarocks.org/modules/dhkolf/dkjson).

## License

See `https://github.com/OneLuaPro/dkjson/blob/master/LICENSE`.
