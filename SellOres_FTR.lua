-- Sell Ores FTR | Panel independiente en español, v1.0
-- El motor de acciones es Selux / seltonmt, disponible en su repositorio original.
-- No se redistribuye su código. Se consulta en tiempo de ejecución al pulsar iniciar.
-- No está fijado a un commit: revisar el código original antes de usarlo.
-- No es un cliente oficial de Roblox. No se ha probado dentro de Delta.
local VERSION = '1.0'
local SOURCE = 'https://raw.githubusercontent.com/seltonmt012/sel01-rbx/main/games/sellores.lua'
local PLACE = 122572082932179
local KEY = '__FTR_SELL_PANEL'
local ENABLE = {'autoRoll','autoBuyOre','autoEquip','autoPickup','autoSell','autoUpgrade','autoRoller','autoTunnels','autoFloors','autoFurnace','autoBoost','autoGear','autoOreLevel'}
local function apply(config, enabled)
    -- El interruptor maestro del motor activa también recompensas: no usarlo.
    config.auto = false
    for _, name in ipairs(ENABLE) do config[name] = enabled end
    config.autoRewards = false
    config.maxSpinsPerRound = 0
    -- Mantener un horizonte coherente con la recuperación incremental.
    config.maxPayback = 1800
    config.maxOreLevelPayback = 3600
    config.reachWithin = 600
    config.eventWindow = 0
    config.eventPaybackFactor = 1
    config.waitForEventOreFactor = config.waitForOreFactor or 3
    config.keepRarityRank = math.huge
    config.maxUpgradesPerRound = 8
    config.maxOreLevelsPerRound = 8
    config.settleTime = math.max(0.25, tonumber(config.settleTime) or 0.25)
    config.cycleWait = math.max(1, tonumber(config.cycleWait) or 1)
    config.spendEvery = math.max(8, tonumber(config.spendEvery) or 8)
    config.boostPlaceOre = true
end
local function finite(n)
    n = tonumber(n)
    return n and n == n and n > -math.huge and n < math.huge and n or nil
end
local function compact(n)
    n = finite(n)
    if not n then return '--' end
    local a = math.abs(n)
    for _, unit in ipairs({{1e15,'Qa'},{1e12,'T'},{1e9,'B'},{1e6,'M'},{1e3,'K'}}) do
        if a >= unit[1] then return string.format('%.2f%s', n/unit[1], unit[2]) end
    end
    return string.format('%.0f',n)
end
local function payback(cost, incrementalPerSecond)
    cost, incrementalPerSecond = finite(cost), finite(incrementalPerSecond)
    if not cost or cost < 0 or not incrementalPerSecond or incrementalPerSecond <= 0 then return math.huge end
    return cost/incrementalPerSecond
end
local function furnaceModel(raw, capacity)
    raw, capacity = finite(raw), finite(capacity)
    if not raw or not capacity or raw < 0 or capacity < 0 then return nil end
    local processed = math.min(raw, capacity)
    -- Modelo ideal con venta del excedente sin procesar, no ingreso garantizado.
    return raw + 0.5*processed, processed
end
local function duration(s)
    s = finite(s)
    if not s or s < 0 then return '--' end
    if s < 60 then return string.format('%.0f s',s) end
    if s < 3600 then return string.format('%.1f min',s/60) end
    return string.format('%.1f h',s/3600)
end
local function makeAdapter(onConfig)
    -- Contrato UI del motor público: captura su configuración sin abrir su menú.
    local function noop() end
    local reader = {set=noop, Set=noop}
    local card = {Toggle=noop, Button=noop, Readout=function() return reader end,
        Stepper=function() return noop end}
    local page = {Card=function() return card end}
    local window = {gui={Destroy=noop}, Page=function() return page end,
        Home=noop, Refresh=noop, SetStatus=noop, Destroy=noop}
    return {config=function(_, cfg) onConfig(cfg) end, Window=function() return window end,
        icon=setmetatable({}, {__index=function() return '' end}),
        theme=setmetatable({}, {__index=function() return Color3.fromRGB(100,160,140) end})}
end
-- Permite probar exclusivamente funciones puras con un intérprete Lua estándar.
if rawget(_G,'__FTR_SELFTEST') == true then
    return {apply=apply, compact=compact, finite=finite, payback=payback, furnaceModel=furnaceModel, duration=duration, makeAdapter=makeAdapter}
end
local Players = game:GetService('Players')
local UIS = game:GetService('UserInputService')
local RunService = game:GetService('RunService')
local plr = Players.LocalPlayer
if not plr then error('Sell Ores FTR: jugador local no disponible') end
local old = _G[KEY]
if type(old)=='table' and type(old.close)=='function' then pcall(old.close) end
local app = {alive=true, active=false, loading=false, engine=nil, cfg=nil, generation=nil, links={}, camera=nil}
_G[KEY] = app
local function connect(sig, fn)
    local c = sig:Connect(fn)
    app.links[#app.links+1] = c
    return c
end
local function create(class, parent, props)
    local obj = Instance.new(class)
    for k,v in pairs(props or {}) do obj[k]=v end
    if parent then obj.Parent=parent end
    return obj
end
local color = {bg=Color3.fromRGB(17,25,31), card=Color3.fromRGB(30,42,48),
    text=Color3.fromRGB(240,246,245), dim=Color3.fromRGB(167,189,188),
    on=Color3.fromRGB(29,135,104), off=Color3.fromRGB(62,74,84), err=Color3.fromRGB(246,163,130)}
local function round(obj, r) create('UICorner',obj,{CornerRadius=UDim.new(0,r or 10)}) end
local screen = create('ScreenGui',nil,{Name='SellOresFTR',ResetOnSpawn=false,IgnoreGuiInset=false,DisplayOrder=500,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local mounted = false
for _, parentFn in ipairs({function() return type(gethui)=='function' and gethui() end,
    function() return plr:WaitForChild('PlayerGui',10) end}) do
    local ok, parent = pcall(parentFn)
    if ok and parent then
        local good = pcall(function() screen.Parent=parent end)
        if good and screen.Parent then mounted=true; break end
    end
end
if not mounted then screen:Destroy(); error('Sell Ores FTR: no se pudo montar el panel') end
local bubble = create('TextButton',screen,{Name='FTR',Size=UDim2.fromOffset(54,54),Position=UDim2.new(0,12,0.35,0),BackgroundColor3=color.off,Text='FTR',TextColor3=color.text,Font=Enum.Font.GothamBold,TextSize=15,AutoButtonColor=false,Active=true})
round(bubble,27)
local panel = create('Frame',screen,{Name='Panel',AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromOffset(320,278),BackgroundColor3=color.bg,BorderSizePixel=0,Visible=true,Active=true})
round(panel,14)
create('UIStroke',panel,{Color=Color3.fromRGB(68,100,95),Thickness=1,Transparency=0.3})
local scale = create('UIScale',panel,{Scale=1})
local function label(y,h,text,size,bold)
    return create('TextLabel',panel,{Position=UDim2.fromOffset(14,y),Size=UDim2.new(1,-28,0,h),BackgroundTransparency=1,Text=text,TextSize=size or 13,TextColor3=bold and color.text or color.dim,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,TextWrapped=true,Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham})
end
local title=label(8,26,'SELL ORES | FTR',17,true)
title.Size=UDim2.new(1,-64,0,26)
local hide=create('TextButton',panel,{Size=UDim2.fromOffset(36,30),Position=UDim2.new(1,-44,0,6),BackgroundColor3=color.card,Text='−',TextColor3=color.text,Font=Enum.Font.GothamBold,TextSize=21})
round(hide,8)
local toggle=create('TextButton',panel,{Size=UDim2.new(1,-28,0,44),Position=UDim2.fromOffset(14,43),BackgroundColor3=color.off,Text='Auto Farming Inversión: OFF',TextColor3=color.text,Font=Enum.Font.GothamBold,TextSize=14,TextWrapped=true,AutoButtonColor=false})
round(toggle,10)
local status=label(91,28,'Listo. Pulsa para cargar el motor Selux.',12,false)
local money=label(121,23,'Saldo: --',15,true)
local production=label(145,23,'Producción/min: --',14,true)
local furnace=label(170,21,'Horno: --',12,false)
local target=label(192,32,'Objetivo: --',12,false)
local recent=label(226,36,'Ventas: -- | Compras: --',11,false)
local function setStatus(t, isError)
    status.Text=tostring(t)
    status.TextColor3=isError and color.err or color.dim
end
local function paint()
    toggle.Text=app.loading and 'Cargando motor...' or ('Auto Farming Inversión: '..(app.active and 'ON' or 'OFF'))
    toggle.BackgroundColor3=app.active and color.on or color.off
    bubble.BackgroundColor3=app.active and color.on or color.off
end
local function resize()
    local camera=workspace.CurrentCamera
    if camera then
        local v=camera.ViewportSize
        scale.Scale=math.max(0.5,math.min(1,(v.X-26)/320,(v.Y-38)/278))
    end
end
resize()
local function cameraStart()
    if app.camera then return end
    app.camera={mode=plr.CameraMode,min=plr.CameraMinZoomDistance,max=plr.CameraMaxZoomDistance}
    pcall(function()
        plr.CameraMode=Enum.CameraMode.Classic
        if plr.CameraMaxZoomDistance>=8 then plr.CameraMinZoomDistance=math.max(plr.CameraMinZoomDistance,8) end
    end)
end
local function cameraStop()
    local c=app.camera
    app.camera=nil
    if not c then return end
    pcall(function() plr.CameraMode=c.mode; plr.CameraMinZoomDistance=c.min end)
end
local function cameraTick()
    -- Solo el punto de vista local; no elimina celebraciones ni confirma giros.
    if not app.active then return end
    local cam=workspace.CurrentCamera
    local hum=plr.Character and plr.Character:FindFirstChildOfClass('Humanoid')
    if cam and hum and cam.CameraType==Enum.CameraType.Scriptable then
        pcall(function() cam.CameraSubject=hum; cam.CameraType=Enum.CameraType.Custom end)
    end
end
local function stop(msg)
    app.active=false
    if app.cfg then apply(app.cfg,false) end
    cameraStop()
    paint()
    setStatus(msg or 'En pausa. Una acción en curso puede terminar.')
end
local function shutdown()
    if not app.alive then return end
    stop()
    app.alive=false
    if app.generation and _G.__SELLORES==app.generation then _G.__SELLORES=app.generation+1 end
    for _,c in ipairs(app.links) do pcall(function() c:Disconnect() end) end
    pcall(function() screen:Destroy() end)
    if _G[KEY]==app then _G[KEY]=nil end
end
app.close=shutdown
local function loadEngine()
    if game.PlaceId~=PLACE then
        local rs=game:GetService('ReplicatedStorage')
        if not rs:FindFirstChild('OreMetadata') or not workspace:FindFirstChild('Bases') then
            error('Abre Sell Ores y entra a tu mina primero.',0)
        end
    end
    if type(loadstring)~='function' then error('El executor no dispone de loadstring.',0) end
    if type(fireproximityprompt)~='function' or type(getconnections)~='function' then
        error('El executor no ofrece las dos funciones de interacción que exige el motor.',0)
    end
    local src=game:HttpGet(SOURCE)
    if type(src)~='string' or #src<10000 or #src>500000 then error('Respuesta GitHub inválida.',0) end
    -- Solo comprueba compatibilidad, NO autentica ni garantiza seguridad del código.
    for _, marker in ipairs({'__SELLORES_DBG','__SELLORES','UI.config','UI.Window','autoOreLevel','autoRewards','furnaceRate','activeReserve'}) do
        if not src:find(marker,1,true) then error('El motor cambió: falta '..marker,0) end
    end
    local chunk, err=loadstring(src)
    if not chunk then error('Motor no compila: '..tostring(err),0) end
    local saved=_G.__SEL
    local replacement={}
    if type(saved)=='table' then for k,v in pairs(saved) do replacement[k]=v end end
    replacement.ui=makeAdapter(function(cfg)
        if type(cfg)~='table' then error('Configuración del motor incompatible.',0) end
        app.cfg=cfg
        apply(cfg,false)
    end)
    local before=_G.__SELLORES
    _G.__SEL=replacement
    local ok, result=pcall(chunk)
    if _G.__SEL==replacement then _G.__SEL=saved end
    local after=_G.__SELLORES
    if type(after)=='number' and after~=before then app.generation=after end
    if not ok then error('Falló inicio del motor: '..tostring(result),0) end
    local e=_G.__SELLORES_DBG
    if type(e)~='table' or e.CONFIG~=app.cfg or type(e.STATE)~='table' or type(e.INCOME)~='table' or type(e.cycle)~='function' then
        error('Interfaz interna incompatible; no se activa el farmeo.',0)
    end
    if not app.alive then error('Panel cerrado durante carga.',0) end
    if not app.generation then error('No se detectó una nueva sesión del motor.',0) end
    app.engine=e
end
local function start()
    if app.loading or not app.alive then return end
    if app.engine and _G.__SELLORES~=app.generation then app.engine=nil; app.cfg=nil end
    if not app.engine then
        app.loading=true; paint(); setStatus('Conectando con GitHub...')
        local ok,err=pcall(loadEngine)
        app.loading=false
        if not app.alive then
            if app.cfg then apply(app.cfg,false) end
            if app.generation and _G.__SELLORES==app.generation then _G.__SELLORES=app.generation+1 end
            return
        end
        if not ok then
            if app.cfg then apply(app.cfg,false) end
            if app.generation and _G.__SELLORES==app.generation then _G.__SELLORES=app.generation+1 end
            app.engine=nil; app.cfg=nil; app.generation=nil; paint()
            setStatus(tostring(err),true)
            warn('[FTR] '..tostring(err)); return
        end
    end
    app.active=true; apply(app.cfg,true); cameraStart(); paint()
    setStatus('Activo: mina, horno y reinversión.')
end
connect(toggle.Activated,function() if app.active then stop() elseif not app.loading then start() end end)
connect(hide.Activated,function() panel.Visible=false end)
-- Arrastrar burbuja sin abrir el menú accidentalmente; toque breve sí lo abre.
local drag=nil
connect(bubble.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then
        drag={input=input,origin=input.Position,base=bubble.AbsolutePosition,moved=false}
    end
end)
connect(UIS.InputChanged,function(input)
    if not drag then return end
    if input~=drag.input and input.UserInputType~=Enum.UserInputType.MouseMovement then return end
    local d=input.Position-drag.origin
    if d.Magnitude>8 then drag.moved=true end
    if drag.moved then
        local camera=workspace.CurrentCamera
        local v=camera and camera.ViewportSize or Vector2.new(800,450)
        bubble.Position=UDim2.fromOffset(math.clamp(drag.base.X+d.X,0,math.max(0,v.X-54)),math.clamp(drag.base.Y+d.Y,0,math.max(0,v.Y-80)))
    end
end)
connect(UIS.InputEnded,function(input)
    if drag and input==drag.input then
        local moved=drag.moved; drag=nil
        if not moved then panel.Visible=not panel.Visible end
    end
end)
local phases={idle='En espera',sold='Vendiendo',rolled='Girando minerales',spent='Revisando inversiones',['bought ore']='Comprando mineral',['picked up']='Recogiendo caja',['carrying crate']='Transportando caja'}
local targets={ore='Mineral',floor='Nuevo piso',tunnel='Túnel',furnace='Horno',drill='Perforación'}
local function showStats()
    local e=app.engine
    if not e then return end
    if _G.__SELLORES~=app.generation then
        stop('El motor se reinició. Pulsa para reconectar.'); app.engine=nil; app.cfg=nil; return
    end
    local s=e.STATE
    local raw=finite(plr:GetAttribute('DroneEarningsPerMinute'))
    local income=finite(e.INCOME.perSecond)
    local perMin=raw and raw>0 and raw or (income and income*60)
    money.Text='Saldo: $'..compact(s.money)
    production.Text='Producción/min: $'..compact(perMin)
    local f
    if type(e.furnaceRate)=='function' then local ok,value=pcall(e.furnaceRate); if ok then f=finite(value) end end
    if f then
        local model=perMin and furnaceModel(perMin/60,f)
        furnace.Text='Horno: $'..compact(f)..'/s | '..(model and 'Potencial $'..compact(model*60)..'/min' or '+50%')
    end
    if app.active and type(e.activeReserve)=='function' then
        local ok,n,c,p=pcall(e.activeReserve)
        if ok and n and finite(c) and c>0 then
            target.Text='Objetivo: '..(targets[n] or tostring(n))..' $'..compact(c)..' | Retorno '..duration(p)
        else target.Text='Objetivo: evaluando mejoras' end
        local phase=tostring(s.phase or 'idle')
        setStatus('Activo: '..(phases[phase] or (phase:find('saving for',1,true) and 'Ahorrando para mineral' or 'Procesando')))
    elseif not app.active then target.Text='Objetivo: en pausa' end
    recent.Text='Ventas: '..tostring(s.sells or 0)..' | Minerales: '..tostring(s.oresBought or 0)..' | Niveles: '..tostring(s.oreLevels or 0)
end
local elapsed=0
connect(RunService.Heartbeat,function(dt)
    if not app.alive then return end
    cameraTick()
    elapsed=elapsed+dt
    if elapsed>=1 then
        elapsed=0; resize()
        local ok,err=pcall(showStats)
        if not ok then warn('[FTR] Estado: '..tostring(err)) end
    end
end)
paint()
print('[FTR] Panel '..VERSION..' listo. Motor original: seltonmt. Se carga al activar.')
