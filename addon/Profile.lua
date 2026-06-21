local Profile = KCDM.Module("Profile")
local internal = KCDM.Module("ProfileInternal")
internal.Facade = Profile

local function bindBoundary(boundaryName)
    local boundary = internal[boundaryName]
    if type(boundary) ~= "table" or type(boundary.Bind) ~= "function" then
        error("KCDM.Profile boundary missing: " .. tostring(boundaryName))
    end
    boundary.Bind()
end

bindBoundary("Validation")
bindBoundary("ProfileStore")
bindBoundary("Codec")
bindBoundary("SpecMapping")

KCDM.Profile = Profile
