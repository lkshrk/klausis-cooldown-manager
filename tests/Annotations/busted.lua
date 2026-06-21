---@meta

---@class BustedAssertAre
---@field equal fun(expected:any, actual:any, ...:any)
---@field same fun(expected:any, actual:any, ...:any)

---@class BustedAssert
---@field are BustedAssertAre
---@field equals fun(expected:any, actual:any, ...:any)
---@field same fun(expected:any, actual:any, ...:any)
---@field is_nil fun(value:any, ...:any)
---@field is_true fun(value:any, ...:any)
---@field is_false fun(value:any, ...:any)
---@field is_truthy fun(value:any, ...:any)
---@field is_falsy fun(value:any, ...:any)
---@field is_table fun(value:any, ...:any)
---@field is_not_nil fun(value:any, ...:any)
---@field is_number fun(value:any, ...:any)
---@field is_boolean fun(value:any, ...:any)
---@field is_function fun(value:any, ...:any)
---@field has_error fun(callback:function, ...:any)
---@field has_no_error fun(callback:function, ...:any)
---@field not_error fun(callback:function, ...:any)
---@type BustedAssert
assert = {
    are = {
        equal = function() end,
        same = function() end,
    },
    equals = function() end,
    same = function() end,
    is_nil = function() end,
    is_true = function() end,
    is_false = function() end,
    is_truthy = function() end,
    is_falsy = function() end,
    is_table = function() end,
    is_not_nil = function() end,
    is_number = function() end,
    is_boolean = function() end,
    is_function = function() end,
    has_error = function() end,
    has_no_error = function() end,
    not_error = function() end,
}

---@class BustedSpy
spy = {}

---@class BustedStub
stub = {}

---@class BustedMock
mock = {}

---@class BustedMatch
match = {}
