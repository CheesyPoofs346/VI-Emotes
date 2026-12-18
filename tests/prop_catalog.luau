local fs=require("@lune/fs")
local luau=require("@lune/luau")
local process=require("@lune/process")
local root=process.args[1]or"scripts/lib"
local calls={}
local catalog=luau.load(fs.readFile(root.."/vi_emotes_prop_catalog.luau"),{environment={require=function(name)
    calls[name]=(calls[name]or 0)+1
    return luau.load(fs.readFile(root.."/"..name..".luau"),{injectGlobals=true})()
end},injectGlobals=true})()
local count,props,motions=0,0,{}
for id,defs in catalog.defs do
    count+=1;assert(id~="fn_baller_3ed2cdbd"and id~="fn_office_chariot_32e8126a","Accepted props must stay separate")
    assert(#defs>0 or catalog.hidden[id],"Only explicitly source-hidden sets may be empty")
    for _,def in defs do
        props+=1;assert(#def.models==1 and (def.bone or def.root_space or def.grip)and def.motion)
        assert(catalog.motions[def.motion]);motions[def.motion]=true
        if def.scale then assert(def.scale>0 and def.scale<10)end
        if def.native_anim then assert(def.native_anim.duration>0 and def.native_anim.time>=0)end
    end
end
assert(count==362 and props==548,"Update expected supported catalog totals deliberately")
local homer=catalog.defs.iamevilhomer
assert(#homer==2 and homer[1].grip.side=="l"and homer[2].grip.side=="r")
assert(homer[1].models[1]~=homer[2].models[1])
for _,def in homer do assert(not def.native_anim and not def.bone and not def.root_space,"Each rigid fork must follow its own live finger frame")end
for name in motions do
    local source=catalog.motions[name]()
    assert(source.fps==30 and source.frames>0 and #source.data==4*math.ceil(source.frames*28/3))
    assert(calls[name]==1)
end
for _,id in {"fn_lil_news_van_147741cf","fn_lil_mystery_machine_9be854e3","phoneitin","lildiplodoculus","sadtrombone","summer","beatzbunny","iamevilhomer"}do assert(catalog.defs[id])end
print("PASS 362 generated emote sets, 548 prop parts, independent Homer grips, complete motion dependencies; Baller and chair stay separate")
