local _, addon = ...

local interface = select(4, GetBuildInfo())
assert(type(interface) == "number", "FoxFrames: could not determine client interface version")

addon.ClientFlavor = {
    interface = interface,
    isForever = interface >= 16000 and interface < 20000,
}
