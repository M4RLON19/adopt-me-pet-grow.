-- Sell Ores | Inversion v3.0
-- Archivo unico: calculadora economica y diagnostico local de solo lectura.
-- NO es un autofarm funcional: no existen enlaces verificados de compra/venta.
-- No descarga codigo, no invoca remotes, no automatiza compras ni usa Robux.
local Economy = {}
local function finite(x)
    return type(x) == 'number' and x == x and math.abs(x) < math.huge
end
local function nonnegative(x)
    return finite(x) and x >= 0
end
function Economy.parse(s)
    s = tostring(s or ''):upper():gsub('%s',''):gsub('%$','')
    local n, suffix = s:match('^(%d+%.?%d*)(%a*)$')
    local scales = {['']=1,K=1e3,M=1e6,B=1e9,T=1e12,QA=1e15,QI=1e18}
    if not n or not scales[suffix] then return nil end
    local v=tonumber(n)*scales[suffix]
    if nonnegative(v) then return v end
end
function Economy.format(n)
    for _,p in ipairs({{1e18,'Qi'},{1e15,'Qa'},{1e12,'T'},{1e9,'B'},{1e6,'M'},{1e3,'K'}}) do
        if math.abs(n)>=p[1] then return string.format('%.3g%s',n/p[1],p[2]) end
    end
    return string.format('%.3g',n)
end
-- Valor bruto por minuto. Capacidad = valor bruto que entra al horno por minuto.
-- 'direct' supone que es posible vender el excedente sin hornear.
-- 'oven' supone que solo se vende lo procesado; no cuenta inventario pendiente.
function Economy.saleRate(raw, capacity, mode)
    if not nonnegative(raw) or not nonnegative(capacity) then return nil end
    local processed=math.min(raw,capacity)
    local rate
    if mode=='oven' then rate=1.5*processed end
    if mode=='direct' then rate=raw+.5*processed end
    if nonnegative(rate) then return rate end
    return nil
end
function Economy.rank(balance,reserve,candidates,horizon)
    if not nonnegative(balance) or not nonnegative(reserve) or not finite(horizon) or horizon<=0 then return {} end
    local result={}
    for i,c in ipairs(candidates) do
        local delay=c.delayMin or 0
        if nonnegative(c.cost) and finite(c.deltaPerMin) and c.deltaPerMin>0 and nonnegative(delay) and c.cost<=balance-reserve then
            local payback=delay+c.cost/c.deltaPerMin
            local gain=c.deltaPerMin*math.max(0,horizon-delay)-c.cost
            if finite(gain) and gain>0 then
                result[#result+1]={name=c.name,cost=c.cost,deltaPerMin=c.deltaPerMin,payback=payback,netGain=gain,index=i}
            end
        end
    end
    table.sort(result,function(a,b)
        if a.netGain~=b.netGain then return a.netGain>b.netGain end
        if a.payback~=b.payback then return a.payback<b.payback end
        return a.index<b.index
    end)
    return result
end
local function selfTest()
    assert(math.abs(Economy.parse('4.4T')-4.4e12)<1)
    assert(math.abs(Economy.parse('$694.9M')-694.9e6)<.001)
    assert(Economy.parse('1e9')==nil and Economy.parse('-5')==nil)
    assert(Economy.saleRate(100,60,'direct')==130)
    assert(Economy.saleRate(100,60,'oven')==90)
    assert(Economy.saleRate(100,200,'oven')==150)
    assert(Economy.saleRate(-1,60,'oven')==nil)
    local r=Economy.rank(1000,100,{{name='A',cost=100,deltaPerMin=10},{name='B',cost=300,deltaPerMin=30},{name='C',cost=901,deltaPerMin=10000},{name='D',cost=50,deltaPerMin=0},{name='E',cost=100,deltaPerMin=100,delayMin=31}},30)
    assert(#r==2 and r[1].name=='B' and r[2].name=='A')
    assert(#Economy.rank(10,11,{{name='A',cost=0,deltaPerMin=1}},30)==0)
    assert(#Economy.rank(100,0,{{name='A',cost=100,deltaPerMin=1}},30)==0)
    assert(#Economy.rank(100,0,{{name='A',cost=1,deltaPerMin=math.huge}},30)==0)
end
local testsOK, testsError=pcall(selfTest)
if not testsOK then print('[SellOres 3.0] Prueba economica: '..tostring(testsError)) end
-- Permite probar el motor con Lua estandar sin Roblox.
if game==nil then assert(testsOK,testsError); print('Sell Ores: pruebas economicas OK'); return Economy end
print('[SellOres 3.0] Inicio')
local bootstrapGui, bootstrapStatus
local function boot()
if not game:IsLoaded() then game.Loaded:Wait() end
local Players=game:GetService('Players')
local player=Players.LocalPlayer
for i=1,30 do
    if player then break end
    task.wait(.25); player=Players.LocalPlayer
end
assert(player,'Se requiere un cliente local')
local pg=player:WaitForChild('PlayerGui',15)
assert(pg,'PlayerGui no disponible')
print('[SellOres 3.0] PlayerGui listo')
for _,name in ipairs({'SellOresInvestmentPrototype','SellOresDiagnosticV1','SellOresInvestmentV2','SellOresInvestmentV3'}) do
    local old=pg:FindFirstChild(name)
    if old then old:Destroy() end
end
local function create(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,n) create('UICorner',o,{CornerRadius=UDim.new(0,n)}) end
local white=Color3.fromRGB(240,245,250)
local muted=Color3.fromRGB(166,182,199)
local dark=Color3.fromRGB(18,25,34)
local surface=Color3.fromRGB(34,44,57)
local teal=Color3.fromRGB(24,113,100)
local gui=create('ScreenGui',pg,{Name='SellOresInvestmentV3',ResetOnSpawn=false,DisplayOrder=120})
bootstrapGui=gui
local bubble=create('TextButton',gui,{Position=UDim2.new(1,-68,.25,0),Size=UDim2.fromOffset(52,52),BackgroundColor3=teal,Text='ORE',TextColor3=white,TextSize=14,Font=Enum.Font.GothamBold})
bootstrapStatus=create('TextLabel',gui,{Position=UDim2.new(1,-260,.25,56),Size=UDim2.fromOffset(244,56),BackgroundColor3=dark,TextColor3=white,TextWrapped=true,TextSize=14,Text='Cargando Sell Ores 3.0...'})
round(bubble,24)
local panel=create('Frame',gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.new(.86,0,.86,0),BackgroundColor3=dark,Visible=false})
round(panel,12)
create('UISizeConstraint',panel,{MaxSize=Vector2.new(560,460)})
local function label(parent,text,pos,size,fs)
    return create('TextLabel',parent,{Position=pos,Size=size,Text=text,TextColor3=white,TextSize=fs or 13,TextWrapped=true,BackgroundTransparency=1,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left})
end
local status
local function safe(fn)
    return function(...)
        local ok,err=pcall(fn,...)
        if not ok then
            print('[SellOres 3.0] Accion: '..tostring(err))
            if status and status.Parent then status.Text='Error: '..tostring(err):sub(1,160) end
        end
    end
end
local function button(parent,text,pos,size,fn)
    local b=create('TextButton',parent,{Position=pos,Size=size,Text=text,TextWrapped=true,TextSize=13,TextColor3=white,BackgroundColor3=surface,Font=Enum.Font.GothamBold})
    round(b,7); b.Activated:Connect(safe(fn)); return b
end
label(panel,'SELL ORES | Inversion 3.0',UDim2.fromOffset(12,4),UDim2.new(1,-52,0,26),16)
button(panel,'X',UDim2.new(1,-38,0,5),UDim2.fromOffset(30,24),function() panel.Visible=false end)
status=label(panel,'Solo lectura | autofarm no integrado',UDim2.fromOffset(12,32),UDim2.new(1,-24,0,28),12)
status.TextColor3=muted
local content=create('ScrollingFrame',panel,{Position=UDim2.fromOffset(10,96),Size=UDim2.new(1,-20,1,-106),BackgroundTransparency=1,ScrollBarThickness=5,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y})
create('UIListLayout',content,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
local order=0
local function item(class,props)
    order=order+1; props.LayoutOrder=order
    return create(class,content,props)
end
local function note(text,height)
    return item('TextLabel',{Size=UDim2.new(1,-8,0,height or 34),BackgroundTransparency=1,Text=text,TextWrapped=true,TextColor3=muted,TextSize=12,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left})
end
local function field(text,placeholder,height,multi)
    local b=item('TextBox',{Size=UDim2.new(1,-8,0,height or 36),BackgroundColor3=surface,TextColor3=white,PlaceholderColor3=muted,Text=text,PlaceholderText=placeholder,TextSize=13,Font=Enum.Font.Code,ClearTextOnFocus=false,MultiLine=multi or false,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center})
    round(b,6); return b
end
local function action(text,fn)
    local b=item('TextButton',{Size=UDim2.new(1,-8,0,34),BackgroundColor3=surface,TextColor3=white,Text=text,TextSize=13,Font=Enum.Font.GothamBold})
    round(b,6); b.Activated:Connect(safe(fn)); return b
end
local mode='planner'
local running=false
local alive=true
local generation=0
local scanBusy=false
local snapshots={}
local report=nil
local switch
local function stop()
    running=false; generation=generation+1
    if switch and switch.Parent then switch.Text='Analisis automatico: OFF'; switch.BackgroundColor3=surface end
end
local function clear()
    stop(); switch=nil; order=0
    for _,o in ipairs(content:GetChildren()) do if not o:IsA('UIListLayout') then o:Destroy() end end
    content.CanvasPosition=Vector2.new(0,0)
end
local function clean(s) return tostring(s or ''):gsub('[\r\n]+',' '):sub(1,160) end
local function position(o)
    while o and o~=workspace do
        if o:IsA('Attachment') then return o.WorldPosition end
        if o:IsA('BasePart') then return o.Position end
        if o:IsA('Model') and o.PrimaryPart then return o.PrimaryPart.Position end
        o=o.Parent
    end
end
local function scan()
    if scanBusy then return end
    local root=player.Character and player.Character:FindFirstChild('HumanoidRootPart')
    if not root then status.Text='Personaje no disponible'; return end
    scanBusy=true; status.Text='Escaneando objetos visibles cercanos...'
    local ok,err=pcall(function()
        local origin=root.Position
        local candidates={}
        for i,o in ipairs(workspace:GetDescendants()) do
            if not alive then return end
            if o:IsA('ProximityPrompt') or o:IsA('ClickDetector') or o:IsA('SurfaceGui') or o:IsA('BillboardGui') then
                local anchor=o
                if (o:IsA('SurfaceGui') or o:IsA('BillboardGui')) and o.Adornee then anchor=o.Adornee end
                local p=position(anchor)
                if p then
                    local d=(p-origin).Magnitude
                    if d<=65 then candidates[#candidates+1]={obj=o,dist=d} end
                end
            end
            if i%700==0 then task.wait() end
        end
        table.sort(candidates,function(a,b) return a.dist<b.dist end)
        local rows={'=== ESCANEO LOCAL ===','Lugar: '..tostring(game.PlaceId)}
        for i=1,math.min(#candidates,70) do
            local c=candidates[i]; local o=c.obj
            if o.Parent then
                local s=string.format('%.1f | %s | %s',c.dist,o.ClassName,o:GetFullName())
                if o:IsA('ProximityPrompt') then s=s..' | '..clean(o.ActionText)..' | '..clean(o.ObjectText)..' | habilitado='..tostring(o.Enabled)
                elseif o:IsA('SurfaceGui') or o:IsA('BillboardGui') then
                    local texts={}
                    for _,v in ipairs(o:GetDescendants()) do
                        if (v:IsA('TextLabel') or v:IsA('TextButton')) and v.Text~='' then texts[#texts+1]=clean(v.Text); if #texts>=8 then break end end
                    end
                    s=s..' | '..table.concat(texts,' / ')
                end
                rows[#rows+1]=s
            end
        end
        rows[#rows+1]='Objetos cercanos: '..#candidates..' (maximo 70 mostrados)'
        if not alive then return end
        snapshots[#snapshots+1]=table.concat(rows,'\n')
        if #snapshots>4 then table.remove(snapshots,1) end
        if mode=='scan' and report and report.Parent then report.Text=table.concat(snapshots,'\n\n'); status.Text='Escaneo listo | '..#candidates..' objetos cercanos' end
    end)
    scanBusy=false
    if not ok and alive and mode=='scan' then status.Text='Error: '..clean(err) end
end
local function showScan()
    clear(); mode='scan'; status.Text='Diagnostico local | no ejecuta acciones'
    note('Acercate a tu horno, vendedor o mejoras y pulsa ESCANEAR. Se guardan los ultimos cuatro informes.',44)
    action('ESCANEAR',scan)
    action('COPIAR INFORME',function()
        if #snapshots==0 then status.Text='Primero escanea'; return end
        local text=table.concat(snapshots,'\n\n')
        report.Text=text
        if type(setclipboard)=='function' then
            local ok=pcall(setclipboard,text)
            if ok then status.Text='Informe copiado'; return end
        end
        report:CaptureFocus(); report.CursorPosition=#text+1; report.SelectionStart=1
        status.Text='Copia el texto manualmente'
    end)
    action('BORRAR INFORMES',function() snapshots={}; report.Text=''; status.Text='Informes borrados' end)
    report=field(table.concat(snapshots,'\n\n'),'Informe de objetos',240,true)
end
local plannerState={balance='',reserve='0',horizon='30',candidates='',raw='',capacity='',mode='direct'}
local function showPlanner()
    clear(); mode='planner'; status.Text='Calculadora | no compra ni vende en el juego'
    note('Ingresa cifras observadas (M, B, T, Qa, Qi). No se usan datos de ejemplo como si fueran reales.',36)
    note('Saldo / reserva / horizonte en minutos',22)
    local balance=field(plannerState.balance,'Saldo: ej. 4.4T')
    local reserve=field(plannerState.reserve,'Reserva')
    local horizon=field(plannerState.horizon,'Horizonte en minutos')
    note('Una mejora por linea: nombre | costo | ganancia adicional por minuto | espera en minutos (opcional)',44)
    local candidates=field(plannerState.candidates,'Ejemplo: Piso 7 | 100B | 5B | 0',95,true)
    note('Horno: valor bruto producido/min y capacidad bruta procesada/min. Opcional.',35)
    local raw=field(plannerState.raw,'Produccion bruta/min')
    local capacity=field(plannerState.capacity,'Capacidad bruta/min')
    for key,box in pairs({balance=balance,reserve=reserve,horizon=horizon,candidates=candidates,raw=raw,capacity=capacity}) do
        local k,b=key,box
        b:GetPropertyChangedSignal('Text'):Connect(function() plannerState[k]=b.Text end)
    end
    local ovenMode=plannerState.mode
    local mb
    mb=action('Venta excedente: '..(ovenMode=='direct' and 'directa' or 'solo horno'),function()
        ovenMode=ovenMode=='direct' and 'oven' or 'direct'; plannerState.mode=ovenMode
        mb.Text='Venta excedente: '..(ovenMode=='direct' and 'directa' or 'solo horno')
    end)
    local result
    local function calculate()
        plannerState.balance=balance.Text; plannerState.reserve=reserve.Text; plannerState.horizon=horizon.Text
        plannerState.candidates=candidates.Text; plannerState.raw=raw.Text; plannerState.capacity=capacity.Text
        local b,r,h=Economy.parse(balance.Text),Economy.parse(reserve.Text),tonumber(horizon.Text)
        if not b or not r or not finite(h) or h<=0 then result.Text='Ingresa saldo, reserva y horizonte validos.'; return end
        local opts={}; local invalid=0
        for line in candidates.Text:gmatch('[^\r\n]+') do
            local name,cost,delta,delay=line:match('^([^|]+)|([^|]+)|([^|]+)|([^|]+)$')
            if not name then name,cost,delta=line:match('^([^|]+)|([^|]+)|([^|]+)$'); delay='0' end
            local c,d,t=Economy.parse(cost),Economy.parse(delta),tonumber(delay)
            if name and name:match('%S') and c and d and d>0 and nonnegative(t) then opts[#opts+1]={name=clean(name),cost=c,deltaPerMin=d,delayMin=t} else invalid=invalid+1 end
        end
        local ranked=Economy.rank(b,r,opts,h)
        local lines={string.format('Horizonte: %.3g min | %d opciones validas',h,#opts)}
        if invalid>0 then lines[#lines+1]='Filas invalidas: '..invalid end
        if #ranked==0 then lines[#lines+1]='Ninguna mejora rentable y asequible con estos datos.' end
        for i=1,math.min(10,#ranked) do
            local x=ranked[i]
            lines[#lines+1]=string.format('%d. %s | +%s/min | retorno %.2f min | neto %s',i,x.name,Economy.format(x.deltaPerMin),x.payback,Economy.format(x.netGain))
        end
        local p,q=Economy.parse(raw.Text),Economy.parse(capacity.Text)
        if p and q then local rate=Economy.saleRate(p,q,ovenMode); lines[#lines+1]='Venta estimada/min: '..(rate and Economy.format(rate) or 'fuera de rango'); if p>q then lines[#lines+1]='El horno tiene menos capacidad que la mina.' end end
        result.Text=table.concat(lines,'\n'); status.Text='Estimaciones de datos ingresados | sin compras'
    end
    action('CALCULAR RENTABILIDAD',calculate)
    switch=action('Analisis automatico: OFF',function()
        if running then stop(); return end
        running=true; generation=generation+1; local token=generation
        switch.Text='Analisis automatico: ON'; switch.BackgroundColor3=teal
        task.spawn(function()
            while alive and running and token==generation and mode=='planner' do
                local ok,e=pcall(calculate)
                if not ok then stop(); status.Text='Error: '..clean(e); break end
                task.wait(3)
            end
        end)
    end)
    result=field('','Resultados de rentabilidad',180,true)
end
button(panel,'INVERSION',UDim2.fromOffset(10,62),UDim2.new(.5,-13,0,28),showPlanner)
button(panel,'DIAGNOSTICO',UDim2.new(.5,3,0,62),UDim2.new(.5,-13,0,28),showScan)
bubble.Activated:Connect(function() panel.Visible=not panel.Visible end)
gui.Destroying:Connect(function() alive=false; stop() end)
showPlanner()
bootstrapStatus:Destroy(); bootstrapStatus=nil
if not testsOK then status.Text='Error en pruebas economicas; consulta consola' end
print('[SellOres 3.0] Interfaz lista')
end
local ok,err=pcall(boot)
if not ok then
    local message='[SellOres 3.0] ARRANQUE: '..tostring(err)
    print(message)
    if bootstrapStatus then pcall(function() bootstrapStatus.Text=message end) end
    if not bootstrapStatus and bootstrapGui then pcall(function()
        local l=Instance.new('TextLabel'); l.Size=UDim2.fromOffset(280,80); l.Position=UDim2.fromScale(.3,.2); l.TextWrapped=true; l.Text=message; l.Parent=bootstrapGui
    end) end
end
