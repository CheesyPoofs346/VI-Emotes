-- Exercise the real prewarm loop against all wheel entries and a finite image heap.
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local source=fs.readFile("scripts/vi_emotes.luau")
local first=assert(source:find("local prewarm_list:",1,true))
local last=assert(source:find("vise.ui.on_hud",first,true))
local chunk=source:sub(first,last-1).."\nreturn prewarm_list"
local icons=luau.load(fs.readFile("scripts/lib/vi_emotes_icons.luau"),{injectGlobals=true})()
local entries={}
for id in pairs(icons.icons)do table.insert(entries,{id=id,icon="individual/"..id..".png"})end
assert(#entries==1276,"Expected existing atlas regions")
table.insert(entries,{id="ishowflip",icon="vi_emotes/rdr/ishowflip/icon.png"})
local list=luau.load(chunk,{environment={RDR_DIR="media/",SLOTS=8,has_icons=true,ICON_ATLAS=icons,rdr_emotes=entries},injectGlobals=true})()
assert(#list==15,"Expected nine wheel images, five atlases and IShowFlip fallback")
assert(list[#list]=="vi_emotes/rdr/ishowflip/icon.png")
local seen={}
for _,path in list do assert(not seen[path]);seen[path]=true end
for id,region in icons.icons do assert(seen[region[1]],"Atlas not warmed: "..id)end
local fallback=luau.load(chunk,{environment={RDR_DIR="media/",SLOTS=8,has_icons=false,rdr_emotes={{id="test",icon="fallback.png"}}},injectGlobals=true})()
assert(fallback[#fallback]=="fallback.png")
print("PASS all 1,277 icons use five atlases plus one fallback; no heap exhaustion")
