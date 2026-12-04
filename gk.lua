-- Forbidden Viki R102 TEST — высокий мяч

local env=getgenv()
local function preflight()
 local rep=game:GetService('ReplicatedStorage')
 for _,path in {'Modules.Actions.Sprint','Modules.Actions.GoalkeeperDive','Modules.Gameplay.MatchSettings',
  'Client.Gameplay.Ball.Renderer','Client.Gameplay.Player.GoalkeeperRole','Client.Gameplay.Player.Movement'}do
  local node=rep
  for key in path:gmatch('[^.]+')do node=node and node:FindFirstChild(key)end
  assert(node and node:IsA('ModuleScript'),'Keeper unavailable here: '..path)
 end
 local player=game:GetService('Players').LocalPlayer
 local pm=game:GetService('StarterPlayer'):FindFirstChild('PlayerModule')
 if not pm then local scripts=player:FindFirstChild('PlayerScripts');pm=scripts and scripts:FindFirstChild('PlayerModule')end
 local control=pm and pm:FindFirstChild('ControlModule')
 assert(control,'Keeper: native ControlModule unavailable')
 local controls=require(control)
 assert(type(controls.calculateRawMoveVector)=='function','Keeper: native movement conversion unavailable')
end

local function stopKnown()
 local seen={}
 for _,key in {'ForbiddenViki','ForbiddenUI','KaliVesperUI','ForbiddenSmartFinisher','ForbiddenAutoVolley',
  'KaliRecoveredPerfectCharge','ForbiddenShotFeints','ForbiddenPassAssist','ForbiddenReboundAssist',
  'ForbiddenMagnetBall','ForbiddenDribbleTrick','KaliFlickShot','KaliRecoveredShotAim','KaliRecoveredTackle',
  'KaliRecoveredSilentAim','KaliBallApproach','KaliRecoveredAutoDribble','KaliRecoveredFinesse',
  'ForbiddenDiveAim','KaliRecoveredKeeper','KaliRecoveredStamina'}do
  local old=env[key]
  if old and not seen[old]and type(old.Destroy)=='function'then old.Destroy();seen[old]=true end
  if env[key]==old then env[key]=nil end
 end
end

local function snapshot()
 local saved=env.ForbiddenUI and env.ForbiddenUI.GetSettings and env.ForbiddenUI.GetSettings()
 if type(readfile)=='function'and type(isfile)=='function'and isfile('ForbiddenVikiR102/settings.json')then
  local ok,data=pcall(function()return game:GetService('HttpService'):JSONDecode(readfile('ForbiddenVikiR102/settings.json'))end)
  if ok and type(data)=='table'then saved=data.settings or data end
 end
 return type(saved)=='table'and table.clone(saved)or nil
end

local startFamily=(function()
-- One active keeper in the client. Profiles are independent; ownership of
-- shared game hooks is transferred only after the previous owner is stopped.
return function(c)
 local previous=c.Env.ForbiddenKeeperFamily
 if previous and previous.Loading then error('Another Forbidden keeper is still starting; wait until it finishes',0)end
 local claim={Variant=c.Variant,Loading=true,Closed=false}
 c.Env.ForbiddenKeeperFamily=claim
 local retired=false
 local ok,result=pcall(function()
  c.Preflight()
  local snapshot=c.Snapshot()
  retired=true
  c.Retire(previous)
  local api=c.Build(snapshot)
  assert(type(api)=='table'and type(api.Destroy)=='function','Keeper build returned no unload handle')
  local originalDestroy=api.Destroy
  function api.Destroy(...)
   if claim.Closed or claim.Closing then return end
   claim.Closing=true
   local stopped,failure=pcall(originalDestroy,...)
   claim.Closing=false
   if not stopped then error(failure,0)end
   claim.Closed=true
   if c.Env.ForbiddenKeeperFamily==claim then c.Env.ForbiddenKeeperFamily=nil end
  end
  if api.UI then function api.UI.Destroy()return api.Destroy()end end
  api.Variant=c.Variant;api.Profile=c.Profile
  claim.Active=api;claim.Loading=false
  return api
 end)
 if ok then return result end
 local cleanupFailure
 if retired then
  local cleaned,message=pcall(c.CleanupPartial)
  if not cleaned then cleanupFailure=message end
 end
 if c.Env.ForbiddenKeeperFamily==claim then
  c.Env.ForbiddenKeeperFamily=not retired and previous or nil
 end
 if cleanupFailure then error(tostring(result)..' | partial cleanup failed: '..tostring(cleanupFailure),0)end
 error(result,0)
end

end)()
return startFamily({Env=env,Variant='R60',Profile='ForbiddenVikiR102',Preflight=preflight,Snapshot=snapshot,
Retire=function(previous)
 if previous and previous.Active then previous.Active.Destroy()end
-- Repair the retired recovery TEST's known malformed Protect binding before
-- invoking its real cleanup. Do not suppress cleanup failure or skip Destroy.
do
 local env=getgenv()
 local seen={}
 local function repairContext(context)
  if type(context)~='table'or type(rawget(context,'Resolve'))~='function'
   or type(rawget(context,'Settings'))~='table'or type(rawget(context,'Runtime'))~='table'then return end
  local set=context.SetIdentity
  local get=context.GetIdentity
  context.Protect=function(callback,...)
   local prior
   if type(set)=='function'and type(get)=='function'then
    local ok,value=pcall(get)
    if ok and type(value)=='number'and value==value and math.abs(value)<math.huge then
     local switched=pcall(set,2)
     if switched then prior=value end
    end
   end
   local result=table.pack(pcall(callback,...))
   if prior~=nil then
    local restored,failure=pcall(set,prior)
    if not restored then error('Cannot restore keeper thread identity: '..tostring(failure))end
   end
   return table.unpack(result,1,result.n)
  end
 end
 local function repairApi(api)
  local visited={};local budget=96
  local function visit(value,depth)
   if value==nil or visited[value]or budget<=0 then return end
   visited[value]=true;budget-=1
   if type(value)=='table'then repairContext(value);return end
   local getter=getupvalues or debug and debug.getupvalues
   if type(value)~='function'or depth<=0 or type(getter)~='function'then return end
   local ok,values=pcall(getter,value)
   if ok and type(values)=='table'then
    for _,child in values do if type(child)=='function'or type(child)=='table'then visit(child,depth-1)end end
   end
  end
  repairContext(env.ForbiddenKeeperContext);repairContext(env.OrdinaryAssembledContext)
  visit(api.Step,3);visit(api.Stop,3);visit(api.Destroy,3)
 end
 for _,key in {'ForbiddenKeeperRestored','OrdinaryAssembledKeeper'}do
  local old=env[key]
  if type(old)=='table'and type(old.Destroy)=='function'and not seen[old]then
   repairApi(old)
   old.Destroy()
   seen[old]=true
  end
  if old and seen[old]then env[key]=nil end
 end
end

 stopKnown()
end,
CleanupPartial=stopKnown,
Build=function(savedSnapshot)

local vikiPreviousSettings=savedSnapshot
local vikiPreviousKeeper
if type(vikiPreviousSettings)=='table'then
 vikiPreviousKeeper={}
 for key,value in vikiPreviousSettings do
  if type(key)=='string'and key:sub(1,7)=='keeper.'then vikiPreviousKeeper[key:sub(8)]=value end
 end
 if type(vikiPreviousSettings['keeper.enabled'])=='boolean'then vikiPreviousKeeper.AutoGoalkeeper=vikiPreviousSettings['keeper.enabled']end
end
if not getgenv().KaliRecoveredStamina or getgenv().KaliRecoveredStamina.Version~='2026-11-23-stamina-rebind-v2' then
(function()
-- Port of preserved InfiniteStamina behavior, using the actual game Sprint module.
-- A separate source name makes unloading reversible without clearing game Warmup.
local env=getgenv()
local players=game:GetService('Players')
local player=players.LocalPlayer
local sprint=require(game:GetService('ReplicatedStorage').Modules.Actions.Sprint)
assert(type(sprint.SetUnlimitedStamina)=='function' and type(sprint.HasUnlimitedStamina)=='function','Sprint API changed')
local previous=env.KaliRecoveredStamina
if previous then previous.Destroy() end
local source='KaliRecovered.InfiniteStamina'
local enabled=true
local destroyed=false
local connections={}
local function apply()
    sprint.ClearUnlimitedStaminaSource(source)
    if enabled and not destroyed then
        sprint.SetUnlimitedStamina(player,source,true)
        if player.Character then sprint.SetUnlimitedStamina(player.Character,source,true) end
    end
end
local api={Version='2026-11-23-stamina-rebind-v2'}
local repairs=0
function api.SetEnabled(value)
    assert(not destroyed,'Stamina controller unloaded')
    enabled=value==true;apply()
    print('[recovered-stamina] '..(enabled and 'ON' or 'OFF'))
end
function api.Status()
    return {enabled=enabled,destroyed=destroyed,repairs=repairs,playerUnlimited=sprint.HasUnlimitedStamina(player),
        characterUnlimited=player.Character~=nil and sprint.HasUnlimitedStamina(player.Character)}
end
function api.Destroy()
    if destroyed then return end
    destroyed=true;enabled=false;apply()
    for _,connection in connections do connection:Disconnect() end
    if env.KaliRecoveredStamina==api then env.KaliRecoveredStamina=nil end
end
connections[#connections+1]=player.CharacterAdded:Connect(function(character)
    if enabled and not destroyed then sprint.SetUnlimitedStamina(character,source,true)end
end)
local elapsed=0
connections[#connections+1]=game:GetService('RunService').Heartbeat:Connect(function(dt)
    elapsed+=dt
    if elapsed<.5 then return end
    elapsed=0
    if not enabled or destroyed then return end
    if not sprint.HasUnlimitedStamina(player)then sprint.SetUnlimitedStamina(player,source,true);repairs+=1 end
    local character=player.Character
    if character and not sprint.HasUnlimitedStamina(character)then sprint.SetUnlimitedStamina(character,source,true);repairs+=1 end
end)
connections[#connections+1]=game:GetService('UserInputService').InputBegan:Connect(function(input,processed)
    if env.ForbiddenUI then return end
    if not processed and input.KeyCode==Enum.KeyCode.F4 then api.SetEnabled(not enabled) end
end)
env.KaliRecoveredStamina=api
apply()
print('KALI_STAMINA_STATUS '..game:GetService('HttpService'):JSONEncode(api.Status()))
return api

end)()
end

if not getgenv().KaliRecoveredKeeper or getgenv().KaliRecoveredKeeper.Version~='2026-12-04-r102-keeper-high-ball-timing-test' then
(function()
local createKeeper=(function()
local construct=(function()
-- Ordinary KaliHub Auto Goalkeeper: complete native planner from capture 2026-11-29.
-- Source main SHA256: 4ff27021a725618c595d85725580536ab201e84e52936d12ba040e62a7e5ad94
-- VM boundary utilities are resolved; caller services are explicit named context.
-- Includes original free-flight saves, close-carrier dive, positioning, jump,
-- Legit/Blatant selection, deflection relock, cooldowns, networking and cleanup.
-- Dive Aimbot is a separate subsystem and is not supplied by this module.
-- No hub UI/loader, automatic initialization, profile writes or hidden defaults.
return function(context)
 assert(type(context)=='table','Named goalkeeper context is required')
 local function appendPacked(destination,offset,...)
  local values=table.pack(...)
  table.move(values,1,values.n,offset+1,destination)
 end
 local function unpackPacked(values)return unpack(values,1,values.n)end
 local construct=(function()
return function()
    local l=game:GetService("UserInputService");
    local Input;
    if cloneref then 
        l=cloneref(l);
        Input=l;
    else 
        Input=l;end;
    local l,x={Dive="Modules.Actions.GoalkeeperDive",Dash="Modules.Actions.ActionMotion",Assist="Modules.Actions.GoalkeeperDiveAssist",Actions="Modules.Actions.ActionCommands",Protocol="Modules.Actions.ActionRemoteProtocol",Locks="Modules.Actions.ActionLocks",Contacts="Modules.Actions.GoalkeeperActions",Physics="Modules.Ball.Physics",Carry="Modules.Ball.Carry",Hitboxes="Modules.Gameplay.HitboxSettings",Prediction="Modules.Gameplay.GoalkeeperPrediction",Match="Modules.Gameplay.MatchSettings",Controllers="Modules.Characters.CharacterControllers",Grounding="Modules.Characters.Grounding",Ragdoll="Modules.Characters.Ragdoll",Renderer="Client.Gameplay.Ball.Renderer",Teams="Client.Gameplay.ActorTeams",Practice="Client.Gameplay.PracticeSession",Movement="Client.Gameplay.Player.Movement",Presentation="Client.Gameplay.Actions.GoalkeeperDivePresentation",Slide="Client.Gameplay.Actions.SlideTackleInput",Dodge="Client.Gameplay.Actions.Dodge",Freeze="Client.Gameplay.KickoffFreeze",Replay="Client.Gameplay.Replay.GoalReplay",Clock="Client.Player.CharacterMotionSmoothing",Keybinds="Modules.Gameplay.Keybinds",Role="Client.Gameplay.Player.GoalkeeperRole",Actors="Modules.Characters.Actors",Motion="Modules.Characters.CharacterMotion",Combat="Modules.Characters.CombatHitboxes",Dribble="Modules.Actions.Dodge",Flick="Modules.Actions.RainbowFlick",VolleyLock="Modules.Ball.VolleyLockOn"},{};
    appendPacked(x,0,Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,Enum.KeyCode.Up,Enum.KeyCode.Down,Enum.KeyCode.Left,Enum.KeyCode.Right);
    local m,q,g,S,j,W,t,c,Constants,Modules,State={"Dive","Tackle","Dribble","Jump","RainbowFlick"},{"F","L","R","LF","RF"},{"F","L","R","LF","RF","B","LB","RB"},{Forward={"F"},Left={"L","LF"},Right={"R","RF"},["Left + Right"]={"L","R","LF","RF"}},{"F","LF","L","LB","RF","R","RB","B"},{0.05,0.1,0.2,0.3},{0.1,0.18,0.26},{0.05,0.1,0.15,0.2,0.25,0.3,0.4,0.5,0.6,0.7},{CoverageRange=65,CoverageMinimumDepth=3,CoverageLeadSeconds=0.1,CoverageMaximumLead=2,CoverageStartRadius=0.9,CoverageStopRadius=0.45,CoverageUpdateHz=20,UrgentShotSeconds=0.55,PlannerHz=12,CloseShotPlannerHz=30,SampleStep=0.01,PredictionHorizon=1.6,DetectionRange=100,GoalMarginSeconds=0.045,JumpQueueEstimate=0.05,JumpQueueTimeout=0.45,JumpDiveMinimumAge=0.07,JumpRetrySeconds=0.65,HomeDepth=8,HomeRadius=2.5,PositionDeadzone=0.65,SafeLateralReach=14,PositionResponseSeconds=0.14,PositionStartDeadzone=1.15,HomeStopRadius=1.25,TargetChangeDeadzone=0.2,TargetResponseSeconds=0.16,ManualReleaseGrace=0.18,CachedFrameMaxAge=0.12,MaxFinalCandidates=6,PlannerCostRatio=2,RuntimeErrorRetrySeconds=0.25,RuntimeErrorLimit=3,WaitForecastSeconds=0.35,WaitLaunchReserveSeconds=0.1,WaitContactOrderMarginSeconds=0.035,WaitMinimumSeconds=0.015,WaitUrgentGoalSeconds=0.25,LateCommitSeconds=0.35,LockContactMarginSeconds=0.15,CatchWindowSeconds=0.15,FlickContactLimit=0.18,InterceptMinimumClearance=0.1,TryDiveSeconds=0.4,MissMinimumSpeed=25,MissFrontStuds=3,LegitCommitSeconds=0.14,LegitCommitSpread=0.06,LegitReachSlack=2,LegitTravelMargin=0.055,LegitBounceGap=0.15,LegitWoodworkWide=6,LegitWoodworkHigh=4.5,LegitReboundSeconds=0.6,LegitReadSeconds=0.12,LegitReadFreshSeconds=0.3,LegitReadFloor=0,LegitReadFloorSpread=0.025,LegitBlindFloor=0.06,LegitBlindFloorSpread=0.05,LegitFloorSlider=0.22,LegitJumpLead=0.2,AssistReachLimit=9,RushRange=12,RushGoalDepth=28,RushStep=0.02,RushContactLimit=0.35,RushOutDepth=36,RushOutGap=7,RushOutLane=4,RushOutRetreat=6,RushOutZoneMargin=3,ClaimRange=17,ClaimSettleSeconds=0.5,ClaimDrift=7,ClaimHoldSeconds=0.3,ClaimSideReach=4,ClaimYawReach=0.25},{},{nextActionAt=0,nextJumpAt=0,nextPlanAt=0,coverageNextAt=0,manualActionUntil=0,manualUntil=0};
    State.queueEstimate=Constants.JumpQueueEstimate;
    State.failures=0;
    State.retryAt=0;
    State.leaseId=0;
    State.focused=true;
    State.stick=Vector2.zero;
    State.touches={};
    local N,M=setmetatable,{__mode="k"};
    State.goalBasis=N({},M);
    State.connections={};
    local N,s={},{};
    s.CFrame=CFrame.identity;
    local Y=RaycastParams.new();
    local Q=RaycastParams.new();
    M={Y,Q};
    for H,H in M,nil,nil do 
        H.FilterType=Enum.RaycastFilterType.Exclude;
        H.RespectCanCollide=true;end;
    local selectSaveReserve=(function()
-- An optional early-save margin must not erase the entire remaining contact
-- window on an already-confirmed urgent goal. Native contact checks still run.
return function(frame,reserve,sampleStep)
 if not frame.legit and not frame.miss and not frame.intercept and not frame.loose
  and frame.goalPosition and type(frame.eta)=='number'and frame.eta>0
  and frame.eta<=reserve+sampleStep*2 then
  return 0
 end
 return reserve
end

end)()
    local function saveReserve(frame)return selectSaveReserve(frame,Constants.GoalMarginSeconds,Constants.SampleStep)end
    local makeTrajectoryRelock=(function()
-- Sample revisions are committed only after the native correction completes.
-- Faults stay inside this callback instead of escaping into native motion.
return function(c)
 local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
 local function vector(v)return typeof(v)=='Vector3'and finite(v.X)and finite(v.Y)and finite(v.Z)end
 local function valid(s)return s and finite(s.UpdatedAt)and vector(s.Position)and vector(s.Velocity)
  and(s.Spin==nil or vector(s.Spin))end
 local fields={'FlightStartedAt','StartedAt','MovementSequence','ActionId','LastKickerUserId',
  'LastKickKind','LastPassType','VolleyUserId','Radius','Mode','BlockedGoalTeamName','LastKickerTeamName'}
 local function metadata(a,b)
  for _,key in fields do if a[key]~=b[key]then return true end end
  return false
 end
 local function same(a,b)
  return a and b and a.UpdatedAt==b.UpdatedAt and a.Position==b.Position
   and a.Velocity==b.Velocity and a.Spin==b.Spin and not metadata(a,b)
 end
 local function report(message)if c.Error then pcall(c.Error,tostring(message))end end
 local ready,previous,world=pcall(c.Read)
 if not ready then report(previous);previous=nil;world=nil end
 previous=valid(previous)and table.clone(previous)or nil
 local sample,sampleWorld=previous,world
 local function readSample()return sample,sampleWorld end
 local native,checked=nil,previous
 local trajectoryAllowed=true
 local retryAt,forceRecheck=0,false
 local latestStamp=previous and previous.UpdatedAt
 local function update(controller,now)
  -- Even during a retry, possession/role changes must close the old lease.
  if c.Active and not c.Active(nil)then return end
  if now<retryAt then return end
  if previous and previous.UpdatedAt>now+.1 then
   previous,checked,native=nil,nil,nil;latestStamp=nil
  end
  local state,currentWorld=c.Read()
  if not valid(state)or not currentWorld or state.UpdatedAt>now+.1 then return end
  if latestStamp and state.UpdatedAt<latestStamp then return end
  if c.Active and not c.Active(state)then return end
  local packetGap=latestStamp and state.UpdatedAt-latestStamp or math.huge
  latestStamp=state.UpdatedAt
  if not forceRecheck and currentWorld==world and same(checked,state)then return end
  sample,sampleWorld=table.clone(state),currentWorld
  local changed=not previous or currentWorld~=world or metadata(previous,sample)
  if not changed then
   changed=packetGap>.5
   if not changed then
    local ok,expected=pcall(c.Predict,table.clone(previous),sample.UpdatedAt,currentWorld,{})
    if not ok or not valid(expected)then
     changed=true
    else
     changed=(expected.Position-sample.Position).Magnitude>.5
      or(expected.Velocity-sample.Velocity).Magnitude>3
      or vector(expected.Spin)and vector(sample.Spin)and(expected.Spin-sample.Spin).Magnitude>3
    end
   end
  end
  local allowed=trajectoryAllowed
  -- A pass rejected before a predicted bounce can become a direct goal threat
  -- after an observed bounce, even when native physics predicted it exactly.
  if changed or forceRecheck or not allowed then allowed=not c.Accept or c.Accept(sample,currentWorld,now)end
  local rearm=allowed and(changed or forceRecheck or not trajectoryAllowed)
  if rearm then
   local seed=true
   native=c.Create(function()
    if seed then seed=false;return nil end
    return readSample()
   end,c.Root)
   assert(type(native)=='function','native Dive relock unavailable')
  end
  local result
  if allowed and native then result=native(controller,now)end
  -- No packet is marked handled while Create/interception/ApplyAssist failed.
  checked=sample
  -- Keep the last corrected trajectory as the comparison anchor. Small
  -- revisions must accumulate instead of disappearing packet by packet.
  if changed or rearm or not previous then previous=sample;world=currentWorld end
  trajectoryAllowed=allowed;forceRecheck=false;retryAt=0
  if rearm and c.Changed then pcall(c.Changed)end
  return result
 end
 return function(controller,now)
  if not controller or not finite(now)then return end
  local ok,result=pcall(update,controller,now)
  if not ok then
   native=nil;checked=nil;forceRecheck=true;retryAt=now+.05
   report(result)
   return
  end
  return result
 end
end

end)()
    local function noteSave(reason,frame,plan)
     local now=os.clock();State.lastDecision=reason
     if reason==State.lastRecordedDecision and now<(State.nextDecisionRecordAt or 0)then return end
     State.lastRecordedDecision=reason;State.nextDecisionRecordAt=now+.1
     local ring=State.decisions or {};State.decisions=ring
     local row={at=now,reason=reason,cooldown=math.max(0,State.nextActionAt-now),
      phase=State.ballPhase,motion=State.motionLease~=nil,recovery=State.recovery~=nil}
     if frame then row.eta=frame.eta;row.flight=frame.flightKey;row.age=now-frame.readClock;
      row.reserve=saveReserve(frame);row.miss=frame.miss;row.loose=frame.loose;row.intercept=frame.intercept end
     if frame then
      local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge and v or nil end
      local function xyz(v)if typeof(v)=='Vector3' then return {finite(v.X),finite(v.Y),finite(v.Z)}end end
      local source=frame.source or {};local current=frame.state or {}
      row.pass=frame.pass==true;row.kickKind=source.LastKickKind;row.passType=source.LastPassType;
      row.kicker=source.LastKickerUserId;row.kickerTeam=source.LastKickerTeamName;
      row.actionId=source.ActionId;row.packetSequence=source.MovementSequence;row.packetAt=finite(source.UpdatedAt);
      row.ballId=frame.ballId;row.ballPosition=xyz(current.Position);row.ballVelocity=xyz(current.Velocity);
      row.ballSpin=xyz(current.Spin);row.goalPosition=xyz(frame.goalPosition);row.goalTime=finite(frame.goalTime);
      row.receiverTime=finite(frame.receiverTime);row.receiverUserId=frame.receiverUserId;
      row.receiverHorizon=finite(frame.receiverHorizon);row.lockTime=finite(frame.lockTime);
      row.passReceiveBeforeGoal=frame.passReceiveBeforeGoal;row.passLockBeforeGoal=frame.passLockBeforeGoal;
      row.keeperPosition=frame.rootCF and xyz(frame.rootCF.Position);row.style=frame.legit and 'Legit'or 'Blatant';
      row.blockedGoalTeam=source.BlockedGoalTeamName;
     end
     if plan then row.kind=plan.kind;row.delay=plan.delay;row.contact=plan.contact and plan.contact.time end
     State.decisionSequence=(State.decisionSequence or 0)+1;row.sequence=State.decisionSequence
     ring[(row.sequence-1)%2048+1]=row
    end
    local function keeperHelper1(H)
        return Vector3.new(H.X,0,H.Z);
    end;
    local function keeperHelper2(y)
        return type(y)=="number"and y==y and math.abs(y)<math.huge;
    end;
    local function keeperHelper3(L)
        return typeof(L)=="Vector3"and keeperHelper2(L.X)and keeperHelper2(L.Y)and keeperHelper2(L.Z);
    end;
    local function keeperHelper4(_,v)
        _=keeperHelper1(_);
        return _.Magnitude>1.0E-4 and _.Unit or(v or Vector3.new(0,0,-1));
    end;
    local function hasManualMovement5()
        if not(State.focused)then 
            return false;end;
        if Input:GetFocusedTextBox()then 
            return true;end;
        for v,v in x,nil,nil do 
            if Input:IsKeyDown(v)then 
                return true;end;end;
        if State.stick.Magnitude>0.12 then 
            return true;end;
        local x=(context.Resolve)("Client.Gameplay.Player.AnalogSpeed");
        local v,r=pcall(x and x.GetThumbstickDrag);
        return v and typeof(r)=="Vector2"and r.Magnitude>0.12;
    end;
    local function isNativeJumpHeld6()
        local v=Modules.Keybinds.Get("Jump");
        for r,r in v.KeyCodes or{},nil,nil do 
            for G,f in Modules.Keybinds.GetLinkedKeyCodes(r)do 
                if Modules.Keybinds.IsGamepadKeyCode(f)then 
                    G=Enum.UserInputType.Gamepad1;
                    if Input:IsGamepadButtonDown(G,f)then 
                        return true;end;elseif Input:IsKeyDown(f)then 
                    return true;
                end;end;end;
        for r,r in v.InputTypes or{},nil,nil do 
            if r==Enum.UserInputType.MouseButton1 or r==Enum.UserInputType.MouseButton2 or r==Enum.UserInputType.MouseButton3 then 
                if Input:IsMouseButtonPressed(r)then 
                    return true;end;end;end;
        return false;
    end;
    local function keeperHelper7()
        if not(State.focused)then 
            return false;end;
        local r,G=pcall(isNativeJumpHeld6);
        return if r then G==true else not r;
    end;
    local function keeperHelper8()
        State.positionActive=false;
        State.positionTarget=nil;
        State.positionGoal=nil;
    end;
    local function keeperHelper9(G)
        local f,V=State.moveCharacter,State.ownedMove;
        keeperHelper8();
        local O=false;
        if V then 
            if V.Magnitude>0 then 
                if f then 
                    if f.Parent then 
                        if G then 
                            if hasManualMovement5()and not Input:GetFocusedTextBox()then 
                            else 
                                local G=Modules.Controllers.GetMoveCommand(f);
                                if G.Magnitude>0 then 
                                    if G.Unit:Dot(V.Unit)>0.999 then 
                                        Modules.Controllers.SetMoveCommand(f,Vector3.zero);
                                        O=true;
                                    else end;
                                else end;end;
                        else end;
                    else end;
                else end;
            else end;
        else end;
        State.ownedMove=nil;
        State.moveCharacter=nil;
        (context.Automation).keeperWalking=nil;
        return O;
    end;
    local function keeperHelper10(f)
        State.lastFrame=nil;
        State.keeperWait=nil;
        State.coverageFrame=nil;
        State.centreFrame=nil;
        State.allowPositioning=false;
        State.coverageNextAt=0;
        State.nextPlanAt=0;
        keeperHelper9(f);
    end;
    local function keeperHelper11()
        local V,O=State.diveClockFn,State.diveClockIndex;
        if V then 
        else 
            if getupvalue then 
                if not(getupvalues)then 
                    return nil;end;
            else 
                return nil;end;
            for a,a in getupvalues(Modules.Role.Dive)do 
                if type(a)=="function"then 
                    if debug.info(a,"n")=="performDive"then 
                        V=a;
                        break;end;end;end;
            if not(V)then 
                return nil;end;
            for a=1,40,1 do 
                local e,J=pcall(getupvalue,V,a);
                if not(e)then 
                    break;end;
                if J==Modules.Dive then 
                    local e,J=pcall(getupvalue,V,a+1);
                    O=if e then if type(J)=="number"then a+1 else O else O;
                    break;end;end;
            if not(O)then 
                return nil;end;
            State.diveClockFn=V;
            State.diveClockIndex=O;end;
        local a,e=pcall(getupvalue,V,O);
        return a and type(e)=="number"and e or nil;
    end;
    local function keeperHelper12(O)
        if keeperHelper11()then 
            if setupvalue then 
                pcall(setupvalue,State.diveClockFn,State.diveClockIndex,O);end;end;
    end;
    local ownedRecovery=(function()
-- Own movement sources only. A failed cleanup stays queued for retry instead
-- of forgetting the name while the game still holds its zero-speed multiplier.
return function(c)
 local pending={}
 local function valid(name)return type(name)=='string'and name:match('^GoalkeeperSave%.%d+$')~=nil end
 local api={}
 local function attempt(name,record)
  if c.Clock()<record.nextAt then return end
  record.nextAt=c.Clock()+.1
  local failed=false
  for key,callback in pairs(record.operations)do
   local ok,message=pcall(callback,name)
   if ok then record.operations[key]=nil else failed=true;c.Error(message)end
  end
  if next(record.operations)==nil then pending[name]=nil;c.Cleaned(name)
  elseif failed then c.Waiting(name)end
 end
 function api.Release(name)
  if not valid(name)then return false end
  local record=pending[name]
  if not record then
   record={nextAt=0,operations={clear=c.Movement.ClearMultiplier,unlock=c.Movement.UnlockMovement,
    jump=function(key)return c.Movement.SetJumpStateBlocked(key,false)end}}
   pending[name]=record
  end
  attempt(name,record);return true
 end
 function api.Step()for name,record in pairs(pending)do attempt(name,record)end end
 function api.Pending()local count=0;for _ in pairs(pending)do count+=1 end;return count end
 function api.Caught(record,at)
  if not record or not valid(record.lockName)or record.caughtAt then return end
  record.caughtAt=at or c.Clock();c.Caught()
 end
 function api.RestoreAt(record,constants)
  local normal=record.diveAt+constants.MovementRestoreStartsAtSeconds
  if record.caughtAt then return math.min(normal,math.max(record.caughtAt,record.diveAt+constants.CaughtMovementRestoreStartsAtSeconds))end
  return normal
 end
 return api
end

end)()({Clock=os.clock,Movement={
 ClearMultiplier=function(name)return Modules.Movement.ClearMultiplier(name)end,
 UnlockMovement=function(name)return Modules.Movement.UnlockMovement(name)end,
 SetJumpStateBlocked=function(name,value)return Modules.Movement.SetJumpStateBlocked(name,value)end},
 Error=function(message)State.lastRecoveryError=tostring(message):sub(1,240)end,
 Cleaned=function()end,Waiting=function()end,Caught=function()State.latchedCatches=(State.latchedCatches or 0)+1 end})
    local function keeperHelper13()
        local a=State.recovery;
        if not(a)then 
            return;end;
        State.recovery=nil;
        ownedRecovery.Release(a.lockName);
    end;
    local function restoreMovement14()
        ownedRecovery.Step();
        local e=State.recovery;
        if not(e)then 
            return;end;
        local J,U=os.clock(),Modules.Dive.Constants;
        if (context.HasOwnedBall)()then 
            ownedRecovery.Caught(e,J);end;
        e.restoreAt=ownedRecovery.RestoreAt(e,U);
        if J<e.restoreAt then 
            return;end;
        local A=(J-e.restoreAt)/U.MovementRestoreSeconds;
        if A>=1 then 
            keeperHelper13();
            return;end;
        J=Modules.Dash.GetRestoreEase(A);
        pcall(Modules.Movement.SetMultiplier,e.lockName,{WalkSpeed=J,JumpHeight=J});
        if not(e.jumpFreed)then 
            if A*U.MovementRestoreSeconds>=U.MovementRestoreSeconds-Modules.Dash.Constants.JumpRestoreLeadSeconds then 
                e.jumpFreed=true;
                pcall(Modules.Movement.SetJumpStateBlocked,e.lockName,false);end;end;
    end;
    local function finishMotionLease15(J,U)
        local A=State.motionLease;
        if A then 
            if U then 
                if A~=U then 
                    return;end;end;
        else 
            return;end;
        State.motionLease=nil;
        U=A.controller;
        if State.controller==U then 
            State.controller=nil;end;
        A.closed=true;
        if J then 
            if U then 
                pcall(U.Cancel);end;
            pcall(Modules.Locks.Clear,(context.Player),Modules.Locks.LockNames.GoalkeeperDive);
            pcall(Modules.Movement.ClearServerRagdollSuppression,A.lockName);end;
        if A.lockHeld then 
            A.lockHeld=false;
            if if J then not J else A.diveAt then 
                keeperHelper13();
                State.recovery={lockName=A.lockName,diveAt=A.diveAt,caughtAt=A.caughtAt,restoreAt=ownedRecovery.RestoreAt(A,Modules.Dive.Constants)};
            else 
                ownedRecovery.Release(A.lockName);end;end;
    end;
    local function keeperHelper16()
        local U=State.motionLease;
        if not(U)then 
            return;end;
        if U.root.Parent then 
            if (context.Player).Character~=U.character then 
                finishMotionLease15(true,U);
                return;end;
        else 
            finishMotionLease15(true,U);
            return;end;
        local A=U.controller;
        if A then 
            if type(A.IsActive)=="function"then 
                local R,X=pcall(A.IsActive);
                if R then 
                    if X==false then 
                        finishMotionLease15(false,U);
                        return;end;end;end;end;
        if os.clock()>=U.deadline then 
            finishMotionLease15(true,U);end;
    end;
    local function keeperHelper17()
        local A=State.jump;
        if A then 
            if not(A.latch)then 
                return;end;
        else 
            return;end;
        if not(keeperHelper7())then 
            Modules.Movement.ReleaseJump();end;
        A.latch=false;
    end;
    local function releaseQueuedJump18()
        local R=State.jump;
        if R then 
            if R.phase~="QUEUED"then 
                return false;end;
        else 
            return false;end;
        if not(keeperHelper7())then 
            State.jumpBlockOwned=true;
            local R,X=pcall(Modules.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",true),pcall(Modules.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",false);
            State.jumpBlockOwned=not X;
            assert(R and X);end;
        keeperHelper17();
        State.jump=nil;
        return true;
    end;
    local function keeperHelper19(X,B)
        local P=(context.Runtime).Running and (context.Settings).AutoGoalkeeper and not State.failed and (context.Player).Character==X and B.Health>0 and Modules.Match.IsGoalkeeperCharacter(X)and os.clock()>=State.manualActionUntil;
        return P;
    end;
    local function keeperHelper20(B,P)
        if Modules.Controllers.IsSuspended(B)then 
            return true;end;
        local p;
        if type(Modules.Ragdoll.IsLocallyRagdolled)=="function"then 
            p=Modules.Ragdoll.IsLocallyRagdolled((context.Player));
        else 
            if type(Modules.Ragdoll.IsActorRagdolled)=="function"then 
                p=Modules.Ragdoll.IsActorRagdolled((context.Player),B);
            else 
                if type(Modules.Ragdoll.IsEnabled)=="function"then 
                    p=Modules.Ragdoll.IsEnabled(B);
                else 
                    return true;end;end;end;
        B=p or Modules.Freeze.IsFrozen()or Modules.Replay.IsActive()or Modules.Slide.IsSlideTackling()or Modules.Dodge.IsDribbling()or Modules.Dive.IsDiveConstraintActive(P)or Modules.Locks.HasGoalkeeperDiveBlock((context.Player),Modules.Renderer.GetVolleyLockUserId())or#Modules.Movement.GetZeroWalkSpeedSources()>0;
        return B;
    end;
    local function keeperHelper21(P,p)
        local u=Modules.Practice.GetDefendedGoalPart();
        local Z,z;
        if u then 
        else 
            Z=Modules.Teams.GetActorTeamName((context.Player));
            if not(Z)then 
                return nil;end;
            local E=(context.World):FindFirstChild("Map");
            local K=E and(E:FindFirstChild("Data"));
            local E,n=K and(K:FindFirstChild(Z)),K and K:FindFirstChild(Modules.Match.GetOpposingTeamName(Z));
            u,z=E and(E:FindFirstChild("Goal")),n and(n:FindFirstChild("Goal"));end;
        if u then 
            if not(u:IsA("BasePart"))then 
                return nil;end;
        else 
            return nil;end;
        local E;
        if z and(z:IsA("BasePart"))then 
            E=keeperHelper4(z.Position-u.Position);
        else 
            local z=State.goalBasis[u];
            if z and z.frame==u.CFrame and z.size==u.Size then 
                E=z.forward;
            else 
                E=keeperHelper4(u.Size.X<u.Size.Z*0.5 and u.CFrame.RightVector or u.CFrame.LookVector);
                local K=P.Position-u.Position;
                E=if(if math.abs(keeperHelper1(K):Dot(E))<0.3 then if p then if p.Position then p.Position-u.Position else K else K else K):Dot(E)<0 then-E else E;
                E=if z then if z.forward:Dot(E)<0 then-E else E else E;
                State.goalBasis[u]={frame=u.CFrame,size=u.Size,forward=E};end;end;
        return{goal=u,team=Z,forward=E,right=Vector3.new(-E.Z,0,E.X)};
    end;
    local function keeperHelper22(p,u)
        u=u or p.right;
        local Z,z=p.goal.CFrame,p.goal.Size;
        return math.max(0.5,(math.abs(Z.RightVector:Dot(u))*z.X+math.abs(Z.UpVector:Dot(u))*z.Y+math.abs(Z.LookVector:Dot(u))*z.Z)*0.5);
    end;
    local function keeperHelper23(u,Z)
        if Modules.Practice.IsActive()then 
            return true;end;
        local z,E=Modules.Teams.GetActorTeamName((context.Player)),Modules.Teams.GetActorTeamName(u);
        return z~=nil and E~=nil and z~=E and not Modules.Match.IsGoalkeeperCharacter(Z);
    end;
    local function keeperHelper24(Z)
        local z;
        if Z.team then 
            z=Z.goal.Parent;
        else 
            local E=(context.World):FindFirstChild("Lobby");
            z=E and(E:FindFirstChild("Practice"));end;
        Z=z and(z:FindFirstChild("Goalkeeper"));
        return Z and Z:IsA("BasePart")and Z or nil;
    end;
    local function keeperHelper25(z,E)
        local K=z.CFrame:PointToObjectSpace(E);
        return math.abs(K.X)<=z.Size.X*0.5 and math.abs(K.Z)<=z.Size.Z*0.5;
    end;
    local function keeperHelper26(E,K,n,I,o)
        if keeperHelper1(n.Position-K.Position).Magnitude>Constants.ClaimRange then 
            return nil;end;
        K=n.Position-E.goal.Position;
        local b=K:Dot(E.forward);
        if b<keeperHelper22(E,E.forward)then 
            return nil;end;
        local h=keeperHelper24(E);
        if h then 
            if not(keeperHelper25(h,n.Position))then 
                return nil;end;elseif b>Constants.RushGoalDepth then 
            return nil;elseif math.abs(K:Dot(E.right))>keeperHelper22(E)+2 then 
            return nil;
        end;
        h=Modules.Physics.GetStateAtTime(n,o+Constants.ClaimSettleSeconds,I,{});
        if keeperHelper1(h.Position-n.Position).Magnitude>Constants.ClaimDrift then 
            return nil;end;
        return h.Position;
    end;
    local function buildThreatBounds27(K,n,I,o,b)
        if keeperHelper1(I.Position-n.Position).Magnitude>Constants.DetectionRange then 
            return false;end;
        if I.Velocity:Dot(K.forward)>2 then 
            return false;end;
        n=keeperHelper24(K);
        local h=n and{CFrame=n.CFrame,Size=Vector3.new(n.Size.X,100,n.Size.Z)}or{CFrame=CFrame.lookAt(K.goal.Position+K.forward*Constants.RushGoalDepth*0.5,K.goal.Position+K.forward*(Constants.RushGoalDepth*0.5+1)),Size=Vector3.new(keeperHelper22(K)*2+4,100,Constants.RushGoalDepth)};
        return Modules.Physics.GetFirstBoxEntry(I,o,h,b,Constants.PredictionHorizon)~=nil;
    end;
    local function keeperHelper28(n)
        local I=n.goal;
        local o=I.CFrame:VectorToObjectSpace(n.forward);
        local function n(b)
            local h=math.abs(b)>0.7 and Constants.MissFrontStuds*2 or (context.Settings).KeeperMissMargin*2;
            return h;
        end;
        return{CFrame=I.CFrame,Size=I.Size+Vector3.new(n(o.X),n(o.Y),(n(o.Z)))};
    end;
    local function keeperHelper29(I,o)
        local b,h;
        if keeperHelper2(o.FlightStartedAt)then 
            b,h="flight:",o.FlightStartedAt;
        else 
            if keeperHelper2(o.ActionId)then 
                b,h="action:",o.ActionId;
            else 
                b,h="legacy:",o.StartedAt;end;end;
        if N.ballId~=I or N.kind~=b or N.value~=h then 
            N.ballId=I;
            N.kind=b;
            N.value=h;
            N.key=tostring(I)..":"..b..tostring(h);end;
        return N.key;
    end;
    local function keeperHelper30()
        local I,o=Modules.Renderer.GetMatchBallId(),Modules.Renderer.GetOwnedUserId();
        if o~=nil then 
            return{phase="OWNED",ballId=I,owner=o};end;
        local o,b=Modules.Renderer.GetAuthoritativeMovementState();
        if o then 
            if not(b)then 
                return{phase="UNAVAILABLE",ballId=I};end;
        else 
            return{phase="UNAVAILABLE",ballId=I};end;
        if keeperHelper3(o.Position)then 
            if not(keeperHelper3(o.Velocity))then 
                return{phase="INVALID",ballId=I};end;
        else 
            return{phase="INVALID",ballId=I};end;
        return{phase=o.VolleyUserId and"VOLLEY"or"MOVEMENT",state=o,world=b,ballId=I,flightKey=keeperHelper29(I,o)};
    end;
    local function keeperHelper31(I)
        if I then 
            if keeperHelper3(I.Position)then 
                if not(keeperHelper3(I.Velocity))then 
                    return nil;end;
            else 
                return nil;end;
        else 
            return nil;end;
        return{movementSequence=keeperHelper2(I.MovementSequence)and I.MovementSequence or nil,actionId=keeperHelper2(I.ActionId)and I.ActionId or nil,flightStartedAt=keeperHelper2(I.FlightStartedAt)and I.FlightStartedAt or nil,radius=keeperHelper2(I.Radius)and I.Radius or nil,blockedGoalTeam=I.BlockedGoalTeamName,lastKickerUserId=I.LastKickerUserId,lastPassType=I.LastPassType,lastKickerTeam=I.LastKickerTeamName,lastKickKind=I.LastKickKind};
    end;
    local function keeperHelper32(o,b)
        if o==b then 
            return true;end;
        if o then 
            if not(b)then 
                return false;end;
        else 
            return false;end;
        return o.movementSequence==b.movementSequence and o.actionId==b.actionId and o.flightStartedAt==b.flightStartedAt and o.radius==b.radius and o.blockedGoalTeam==b.blockedGoalTeam and o.lastKickerUserId==b.lastKickerUserId and o.lastPassType==b.lastPassType and o.lastKickerTeam==b.lastKickerTeam and o.lastKickKind==b.lastKickKind;
    end;
    local flightPacketChanged=(function()
-- Compare packets at the same physical time; include spin revisions in both the
-- early equality gate and memoization. An unchanged timestamp is not identity.
return function(frame,packet,predict)
 local old,new=frame.source,packet.state
 if not old or not new then return false end
 if packet.world~=frame.world then return true end
 local stamp,previous=new.UpdatedAt,old.UpdatedAt
 if type(stamp)~='number'or type(previous)~='number'or stamp~=stamp or previous~=previous then return true end
 if stamp<previous then return false end
 if stamp==previous and new.Position==old.Position and new.Velocity==old.Velocity and new.Spin==old.Spin then return false end
 local checked=frame.checkedPacket
 if checked and checked.at==stamp and checked.position==new.Position and checked.velocity==new.Velocity and checked.spin==new.Spin then return checked.changed end
 local changed=stamp-previous>.5
 if not changed then
  local ok,expected=pcall(predict,table.clone(old),stamp,packet.world,{})
  if ok and expected and keeperHelper3(expected.Position)and keeperHelper3(expected.Velocity)then
   changed=(expected.Position-new.Position).Magnitude>.5 or(expected.Velocity-new.Velocity).Magnitude>3
    or typeof(expected.Spin)=='Vector3'and typeof(new.Spin)=='Vector3'and(expected.Spin-new.Spin).Magnitude>3
  else
   changed=true -- Unknown prediction cannot validate the cached contact plan.
  end
 end
 frame.checkedPacket={at=stamp,position=new.Position,velocity=new.Velocity,spin=new.Spin,changed=changed}
 return changed
end

end)()
    local function keeperHelper33(b,h)
        local k,d=b.sourceTrajectory,h.state;
        if k then 
            if not(d)then 
                return false;end;
        else 
            return false;end;
        if keeperHelper3(d.Position)then 
            if not(keeperHelper3(d.Velocity))then 
                return true;end;
        else 
            return true;end;
        if flightPacketChanged(b,h,Modules.Physics.GetStateAtTime)then return true end;
        local b,h,iy,Ty=keeperHelper2(d.MovementSequence)and d.MovementSequence or nil,keeperHelper2(d.ActionId)and d.ActionId or nil,keeperHelper2(d.FlightStartedAt)and d.FlightStartedAt or nil,keeperHelper2(d.Radius)and d.Radius or nil;
        return k.movementSequence~=b or k.actionId~=h or k.flightStartedAt~=iy or k.radius~=Ty or k.blockedGoalTeam~=d.BlockedGoalTeamName or k.lastKickerUserId~=d.LastKickerUserId or k.lastPassType~=d.LastPassType or k.lastKickerTeam~=d.LastKickerTeamName or k.lastKickKind~=d.LastKickKind;
    end;
    local planDeadline=(function()
return function(frame,scheduled,now,costRatio,sampleStep)
 local deadline=math.max(scheduled,now+math.max(0,now-frame.readClock)*costRatio)
 -- Cost backoff cannot consume most of an already confirmed goal window.
 if frame.goalPosition and not frame.miss and not frame.loose and not frame.intercept
  and type(frame.eta)=='number'and frame.eta>0 and frame.eta<=.55 then
  local remaining=frame.eta-math.max(0,now-frame.readClock)
  if remaining>0 then deadline=math.min(deadline,now+math.min(sampleStep,remaining*.25))end
 end
 return deadline
end

end)()
    local function keeperHelper34(h)
        local k=(h.near or keeperHelper2(h.eta)and h.eta<=Constants.UrgentShotSeconds)and Constants.CloseShotPlannerHz or Constants.PlannerHz;
        local d=(h.plannerAnchor or h.readClock)+1/k;
        return if keeperHelper2(h.launchAt)then math.min(d,h.launchAt)else d;
    end;
    local function keeperHelper35(k,d)
        k.launchAt=d and d.kind=="DIVE"and keeperHelper2(d.delay)and d.delay>0 and k.readClock+d.delay or nil;
    end;
    local function keeperHelper36(d)
        local iy=d.LastKickerUserId;
        if (context.Settings).KeeperFriendCheck then 
            if type(iy)~="number"then 
                return false;elseif iy<=0 then 
                return false;elseif iy==(context.Player).UserId then 
                return false;
            end;
        else 
            return false;end;
        d=(context.FriendCache)[iy];
        if d==nil then 
            (context.FriendCache)[iy]="Pending";
            task.spawn(function()
                local Ty,ly=pcall((context.Player).IsFriendsWithAsync,(context.Player),iy);
                if (context.Runtime).Running then 
                    (context.FriendCache)[iy]=Ty and ly==true;end;
            end);
            return false;end;
        return d==true;
    end;
    local function readFlightFrame37(iy,Ty,ly)
        local wy,xy=os.clock(),keeperHelper30();
        if xy.phase~="MOVEMENT"then 
            return nil;end;
        local my,qy=table.clone(xy.state),xy.world;
        local gy=keeperHelper21(Ty,my);
        if not(gy)then 
            return nil;end;
        local Sy=Modules.Clock.GetSmoothedServerTime();
        if not(keeperHelper2(Sy))then 
            return nil;end;
        if keeperHelper2(my.UpdatedAt)then 
            if my.UpdatedAt>Sy+0.1 then 
                return nil;end;
            Sy=math.max(Sy,my.UpdatedAt);
        else end;
        local jy,Wy=(context.Settings).KeeperStyle=="Legit",0;
        if jy then 
            local ty,cy=pcall((context.Player).GetNetworkPing,(context.Player));
            Wy=ty and keeperHelper2(cy)and math.clamp(cy*0.5+0.015,0.05,0.15)or 0.065;
            Sy=Sy+Wy;
        else end;
        local ty=Modules.Physics.GetStateAtTime(my,Sy,qy,{});
        if type(ty)~="table"then 
            return nil;elseif keeperHelper3(ty.Position)then 
            if not(keeperHelper3(ty.Velocity))then 
                return nil;end;
        else 
            return nil;
        end;
        local cy=ty.Radius or Modules.Physics.BallRadius;
        if keeperHelper2(cy)then 
            if cy<=0 then 
                return nil;end;
        else 
            return nil;end;
        local Cy=keeperHelper36(my);
        local Fy=my.LastKickerUserId==(context.Player).UserId or gy.team~=nil and my.LastKickerTeamName==gy.team;
        local Dy=my.LastKickKind==Modules.Actions.Kinds.RainbowFlick;
        local Ny=my.LastKickKind==Modules.Actions.KickKinds.Pass or my.LastPassType~=nil and my.LastPassType~=Modules.Actions.PassTypes.Shot;
        local My,sy,Yy,Qy;
        -- Native prediction follows the physical flight, including floor, wall
        -- and frame collisions. Entering an expanded near-goal box is not a save.
        -- Legit keeps the same confirmed goal threat instead of replacing it
        -- with an earlier near-post "miss" and losing the real crossing.
        if not Cy and not(gy.team and my.BlockedGoalTeamName==gy.team
            and type(Modules.Match.AreOwnGoalsEnabled)=="function"and not Modules.Match.AreOwnGoalsEnabled())then
            My,sy=Modules.Prediction.GetGoalCrossing(ty,qy,gy.goal,Sy,Modules.Prediction.Constants.GoalCrossingMaximumPredictionSeconds);
        end;
        if My~=nil then 
            if keeperHelper3(My)then 
                if not(keeperHelper2(sy))then 
                    return nil;end;
            else 
                return nil;end;end;
        -- A projected pass after another wall/player contact is not yet a shot.
        -- Keep walking coverage, but wait for the new authoritative flight before
        -- spending Dive. A direct pass into our goal is still a real save threat.
        if Ny and My and keeperHelper2(sy)and sy>Sy then
            local ok,clear=pcall(function()
                local endState=Modules.Physics.GetStateUntilBoundaryHits(table.clone(ty),sy,qy,1);
                return endState and (not endState.BoundaryHits or #endState.BoundaryHits==0);
            end);
            if not ok or not clear then My,sy,Yy,Qy=nil,nil,nil,nil end;
        end;
        local K,k=My and sy-Sy or nil,not jy;
        local Hy=(if jy then k else not Cy)and(if K then K>Constants.PredictionHorizon else not K)and keeperHelper26(gy,Ty,ty,qy,Sy)or nil;
        local z,yy,Ly=(if jy then k else not Cy)and not Fy and not Hy and(if K then K>Constants.PredictionHorizon else not K)and(buildThreatBounds27(gy,Ty,ty,qy,Sy)),Modules.Controllers.GetHumanoidState(iy,ly),Modules.Grounding.GetStandingY(ly,Ty);
        Ly=if keeperHelper2(Ly)then Ly else Ty.Position.Y;
        Fy=(context.World).CurrentCamera;
        k={character=iy,root=Ty,humanoid=ly,rootCF=Ty.CFrame,legit=jy,lead=Wy,cameraCF=Fy and Fy.CFrame or Ty.CFrame,look=keeperHelper4(Ty.CFrame.LookVector),velocity=Ty.AssemblyLinearVelocity,movementVelocity=keeperHelper1(Modules.Controllers.GetLocomotionVelocity(iy,ly)),floorY=Ly,landed=Modules.Controllers.IsLanded(iy,ly),receiveAirborne=yy==Enum.HumanoidStateType.Jumping or yy==Enum.HumanoidStateType.Freefall,jumpSpeed=ly.UseJumpPower and ly.JumpPower or math.sqrt(math.max(0,2*(context.World).Gravity*ly.JumpHeight)),gravity=(context.World).Gravity,state=ty,source=my,world=qy,at=Sy,readClock=wy,sourceTrajectory=keeperHelper31(my),lastKickerUserId=my.LastKickerUserId,flick=Dy,flickControlUntil=Dy and(keeperHelper2(my.FlightStartedAt)and my.FlightStartedAt or Sy)+Modules.Flick.Constants.SelfDeliveryControlSeconds or nil,pass=Ny,ownThrow=my.LastKickerUserId==(context.Player).UserId and my.LastPassType==Modules.Actions.PassTypes.Throw,context=gy,ballId=xy.ballId,flightKey=xy.flightKey,goalPosition=My,goalTime=sy,miss=Yy,woodwork=Qy,eta=K or(Hy or z)and math.huge or nil,loose=Hy~=nil,settle=Hy,intercept=z,near=keeperHelper1(ty.Position-Ty.Position).Magnitude<=Constants.CoverageRange,radius=cy};
        return k;
    end;
    local flightSaveAllowed=(function()
-- A loose ball or a pass entering the penalty area is not a goal threat.
-- Carrier tackles have their own ownership/contact checks outside this gate.
return function(frame,allowMisses)
 if not frame or frame.loose or frame.intercept then return false end
 if not frame.goalPosition or type(frame.eta)~='number'or frame.eta~=frame.eta
  or frame.eta<=0 or frame.eta==math.huge then return false end
 return frame.miss~=true
end

end)()
    local keeperModeAllows=(function()
return function(settings,frame,kind)
 local mode=settings.KeeperDecisionMode
 if mode~='GoalOnly'and mode~='Close'then mode='Dynamic'end
 local range=tonumber(settings.KeeperCloseRange)
 if not range or range~=range or math.abs(range)==math.huge then range=12 end
 range=math.clamp(range,3,25)
 local depth=tonumber(settings.KeeperDangerDepth)
 if not depth or depth~=depth or math.abs(depth)==math.huge then depth=20 end
 depth=math.clamp(depth,5,40)
 local goal=frame.context
 local point=kind=='carrier'and frame.targetPosition or frame.state and frame.state.Position
 if not point or not goal then return false end
 local root=frame.rootCF.Position
 local delta=point-goal.goal.Position
 local forward=delta:Dot(goal.forward)
 local lateral=math.abs(delta:Dot(goal.right))
 local nearby=(point-root).Magnitude<=range
 if kind=='carrier'and typeof(frame.carrierObservedPosition)=='Vector3'then
  -- Network lead is for contact prediction, not for rejecting a carrier who
  -- is already inside the user's configured radius.
  local observed=frame.carrierObservedPosition-root
  local led=point-root
  nearby=math.min(Vector3.new(observed.X,0,observed.Z).Magnitude,Vector3.new(led.X,0,led.Z).Magnitude)<=range
 end
 local goalThreatArea=forward>=0 and forward<=depth and lateral<=keeperHelper22(goal)+range*.25
 if kind=='carrier'then
  if mode=='GoalOnly'or not settings.KeeperCloseRush then return false end
  if mode=='Close'then return nearby end
  local velocity=frame.targetVelocity or Vector3.zero
  local separation=point-root
  local closing=separation.Magnitude>.01 and -velocity:Dot(separation.Unit)or 0
  return nearby or goalThreatArea and closing>1
 end
 -- This gate is applied only after a real future goal crossing is confirmed.
 return mode~='Close'or nearby or goalThreatArea
end

end)()
    local function keeperHelper38(E,K)
        local k=if E.landed then 0 else math.max(E.floorY-E.rootCF.Position.Y,E.velocity.Y*K-0.5*E.gravity*K*K);
        return E.rootCF+E.movementVelocity*K+Vector3.new(0,k,0);
    end;
    local function keeperHelper39(K)
        if not(K.receiveAirborne)then 
            return 0;end;
        local k,iy=math.max(0,K.rootCF.Position.Y-K.floorY),K.velocity.Y;
        if K.gravity>0 then 
            local Ty=math.sqrt(iy*iy+2*K.gravity*k);
            if iy<0 then 
                return 2*k/(Ty-iy);end;
            return(iy+Ty)/K.gravity;end;
        return iy<0 and k/-iy or math.huge;
    end;
    local function keeperHelper40(k,iy,Ty)
        local ly=math.max(0,iy-Ty);
        Ty=math.max(0,k.jumpSpeed*ly-0.5*k.gravity*ly*ly);
        return k.rootCF+k.movementVelocity*iy+Vector3.new(0,Ty,0);
    end;
    local function keeperHelper41(iy)
        local Ty=iy.assist;
        return Ty and Ty.YawRadians~=0 and Modules.Dive.RotateFlatDirection(iy.direction,Ty.YawRadians)or iy.direction;
    end;
    local function keeperHelper42(Ty,ly,wy)
        local xy,my,qy=math.max(0,wy-ly.delay),ly.assist,Modules.Dive.Constants;
        local gy,Sy,jy,Wy=Modules.Dive.GetDistance(Ty.character)+(my and my.ExtraDistance or 0),my and my.InitialVerticalVelocity or qy.InitialVerticalVelocity,my and my.Gravity or qy.GravityStudsPerSecondSquared,keeperHelper41(ly);
        qy,wy=Modules.Dive.GetTravel(xy*(my and my.TravelScale or 1),gy),math.max(Ty.floorY-ly.origin.Position.Y,Sy*xy+0.5*jy*xy*xy);
        return ly.origin+Wy*qy+Vector3.new(0,wy,0);
    end;
    local function keeperHelper43(ly,wy,xy)
        if wy.kind=="HOLD"then 
            return keeperHelper38(ly,xy);end;
        if wy.kind=="JUMP"then 
            return keeperHelper40(ly,xy,wy.queueDelay);end;
        return keeperHelper42(ly,wy,xy);
    end;
    local function keeperHelper44(wy,xy)
        local my={{t=0,p=wy.state.Position}};
        if keeperHelper2(xy)then 
            if xy<=0 then 
                return my;end;
        else 
            return my;end;
        local qy=Constants.SampleStep;
        qy=if wy.eta then if wy.eta<=Constants.UrgentShotSeconds then math.min(qy,0.005)else qy else qy;
        local gy,Sy,jy,Wy,ty={},{},0,false,wy.state;
        while jy<xy-1.0E-6 do 
            jy=math.min(xy,jy+qy);
            if Wy then 
            else 
                ty=Modules.Physics.GetStateAtTime(ty,wy.at+jy,wy.world,ty==gy and Sy or gy);
                Wy=ty.Mode=="Resting"and type(Modules.Physics.IsStateSettled)=="function"and Modules.Physics.IsStateSettled(ty,wy.world);end;
            table.insert(my,{t=jy,p=ty.Position});end;
        return my;
    end;
    local function keeperHelper45(xy,my)
        return{Size=xy.Size+Vector3.new(my,my,my),CFrameOffset=xy.CFrameOffset,Shape=xy.Shape};
    end;
    local function keeperHelper46(my,qy,gy)
        if qy.kind=="HOLD"then 
            return Modules.Hitboxes.ExtendToFeet(gy and Modules.Hitboxes.GoalkeeperAirReceive or Modules.Hitboxes.Receive,my.humanoid,my.root);end;
        if qy.kind=="JUMP"then 
            return Modules.Hitboxes.ExtendToFeet(Modules.Hitboxes.GoalkeeperAirReceive,my.humanoid,my.root);end;
        gy=keeperHelper45(Modules.Hitboxes.AirReceive,math.max(Modules.Contacts.Constants.ContactPadding or 1.25,my.radius*2));
        gy.Size=gy.Size+Vector3.zAxis*(Modules.Dive.Constants.SaveReachStuds*2);
        return gy;
    end;
    local function keeperHelper47(my,qy)
        local gy,Sy=Modules.Hitboxes.AirReceive,Modules.Contacts.Constants.ContactPadding or 1.25;
        if(if gy then not keeperHelper3(gy.Size)else not gy)or gy.Size.X<=0 or gy.Size.Y<=0 or gy.Size.Z<=0 or not keeperHelper2(Sy)then 
            return nil,nil;elseif Sy<0 then 
            return nil,nil;elseif keeperHelper2(my.radius)then 
            if my.radius<=0 then 
                return nil,nil;elseif typeof(gy.CFrameOffset)~="CFrame"then 
                return nil,nil;elseif keeperHelper3(gy.CFrameOffset.Position)then 
                if typeof(qy.origin)~="CFrame"then 
                    return nil,nil;elseif not(keeperHelper3(qy.origin.Position))then 
                    return nil,nil;
                end;
            else 
                return nil,nil;
            end;
        else 
            return nil,nil;
        end;
        Sy=math.max(1.25,Sy,my.radius*2);
        local jy,Wy=(gy.Size+Vector3.new(Sy,Sy,Sy)+Vector3.zAxis*(Modules.Dive.Constants.SaveReachStuds*2))*0.5,CFrame.lookAt(qy.origin.Position,qy.origin.Position+keeperHelper41(qy));
        my=Wy*gy.CFrameOffset;
        local Sy,ty,cy,Cy=my.RightVector,my.UpVector,my.LookVector,Wy:VectorToWorldSpace(gy.CFrameOffset.Position);
        if keeperHelper3(Sy)then 
            if keeperHelper3(ty)then 
                if keeperHelper3(cy)then 
                    if not(keeperHelper3(Cy))then 
                        return nil,nil;end;
                else 
                    return nil,nil;end;
            else 
                return nil,nil;end;
        else 
            return nil,nil;end;
        gy=qy.origin.Position;
        qy=0.01+math.max(math.abs(gy.X),math.abs(gy.Y),math.abs(gy.Z))*1.0E-6;
        my=Vector3.new(math.abs(Sy.X)*jy.X+math.abs(ty.X)*jy.Y+math.abs(cy.X)*jy.Z+qy,math.abs(Sy.Y)*jy.X+math.abs(ty.Y)*jy.Y+math.abs(cy.Y)*jy.Z+qy,math.abs(Sy.Z)*jy.X+math.abs(ty.Z)*jy.Y+math.abs(cy.Z)*jy.Z+qy);
        if not(keeperHelper3(my))then 
            return nil,nil;end;
        return Cy,my;
    end;
    local function keeperHelper48(qy,gy,Sy,jy)
        local Wy=gy.kind=="DIVE"or gy.kind=="JUMP_DIVE";
        local ty,cy=Wy and gy.delay or(gy.kind=="JUMP"and gy.queueDelay+Constants.SampleStep or 0),math.min(qy.eta-saveReserve(qy),Wy and gy.delay+Modules.Dive.Constants.SaveWindowSeconds or Constants.PredictionHorizon);
        cy=if gy.kind=="JUMP"then if qy.gravity>0 then math.min(cy,gy.queueDelay+2*qy.jumpSpeed/qy.gravity)else cy else cy;
        if cy<=ty then 
            return nil;end;
        local Cy,Fy=keeperHelper46(qy,gy),gy.kind=="HOLD"and keeperHelper39(qy)or 0;
        local Dy,Ny,My,sy,Yy=Fy>0 and keeperHelper46(qy,gy,true)or nil,math.huge;
        if Wy then 
            local xy,Qy=keeperHelper47(qy,gy);
            Yy={BallRadius=qy.radius,DiveDirection=keeperHelper41(gy)};
            My,sy=xy,Qy;
        else end;
        local wy,xy,Qy=#Sy;
        local Hy;
        local yy,Ly=0;
        for _y=2,wy,1 do 
            local wy,vy=Sy[_y-1],Sy[_y];
            if vy.t>ty then 
                if wy.t<cy then 
                    local Sy,ry=math.max(ty,wy.t),math.min(cy,vy.t);
                    local ty,Gy,fy,Vy,Oy,ay=xy,Qy,Ny,Hy,yy,Ly;
                    while Sy<ry do 
                        _y=Dy~=nil and Sy<Fy;
                        local ey,Jy,Uy=_y and math.min(ry,Fy)or ry,_y and Dy or Cy,vy.t-wy.t;
                        local Cy,Dy,ry,Ay=wy.p:Lerp(vy.p,(Sy-wy.t)/Uy),wy.p:Lerp(vy.p,(ey-wy.t)/Uy),ty==Sy and Gy or keeperHelper43(qy,gy,Sy),keeperHelper43(qy,gy,ey);
                        Uy=nil;
                        local Ty=true;
                        if sy then 
                            if My then 
                                local wy=Dy-Ay.Position-My;
                                local gy,Ry,Xy,By=math.max(math.abs(wy.X)-sy.X,0),math.max(math.abs(wy.Y)-sy.Y,0),math.max(math.abs(wy.Z)-sy.Z,0),math.max(fy,1.0E-4);
                                local Py=not(gy*gy+Ry*Ry+Xy*Xy>By*By);
                                Uy,Ty=wy,Py;
                            else end;
                        else end;
                        if Ty and(if Wy then Dy.Y-Ay.Position.Y<=Modules.Dive.Constants.MaximumSaveHeight else not Wy)then 
                            local Ty=Wy and CFrame.lookAt(Ay.Position,Ay.Position+Yy.DiveDirection)or Ay;
                            local wy,gy=Modules.Hitboxes.GetMissVector(Ty*Jy.CFrameOffset,Jy,Dy);
                            if wy.Magnitude<fy then 
                                fy,Vy=wy.Magnitude,ey;
                            else end;
                            if wy.Magnitude<1.0E-4 then 
                                Ty=Jy.Size*0.5;
                                local wy=math.sqrt((gy.X/Ty.X)^2+(gy.Z/Ty.Z)^2);
                                Oy=math.max(Oy,1-math.max(wy,math.abs(gy.Y/Ty.Y)));
                            else end;
                        else end;
                        local Ty;
                        if Wy then 
                            local wy=if ay then Sy<ay else not ay;
                            if wy then 
                                if sy then 
                                    if My then 
                                        if Uy then 
                                            local gy=Cy-ry.Position-My;
                                            wy=not(gy.X>sy.X and Uy.X>sy.X or gy.X<-sy.X and Uy.X<-sy.X or gy.Y>sy.Y and Uy.Y>sy.Y or gy.Y<-sy.Y and Uy.Y<-sy.Y or gy.Z>sy.Z and Uy.Z>sy.Z or gy.Z<-sy.Z and Uy.Z<-sy.Z);
                                        else end;
                                    else end;
                                else end;
                            else end;
                            if wy then 
                                if Yy then 
                                    Yy.StartRootCFrame=ry;
                                    Yy.EndRootCFrame=Ay;
                                    local wy=Modules.Contacts.FindDiveSaveContact((context.Player),Cy,Dy,Yy);
                                    Ty=wy and wy.Alpha;
                                else end;
                            else end;
                        else 
                            s.CFrame=Ay;
                            Ty=Modules.Hitboxes.GetSegmentEnterAlpha(s,Jy,Cy+Ay.Position-ry.Position,Dy);end;
                        if keeperHelper2(Ty)then 
                            if Ty>=0 then 
                                if Ty<=1 then 
                                    Jy=Sy+(ey-Sy)*Ty;
                                    if if _y then Jy<Fy else not _y then 
                                        if Jy<qy.eta-saveReserve(qy)-1.0E-6 then 
                                            ay=ay and math.min(ay,Jy)or Jy;
                                            ry=0;
                                            fy=ry;
                                        else end;
                                    else end;
                                else end;
                            else end;
                        else end;
                        Sy,ty,Gy=ey,ey,Ay;end;
                    xy,Qy,Ny,Hy,yy,Ly=ty,Gy,fy,Vy,Oy,ay;
                else end;
            else end;
            if vy.t>=cy then 
                break;end;end;
        if jy then 
            if Ly then 
                if Ny==math.huge then 
                    return nil;end;
            else 
                return nil;end;elseif Ny==math.huge then 
            return nil;
        end;
        return{time=Ly,miss=Ny,clearance=math.max(0,yy),closest=Ly or Hy};
    end;
    local function keeperHelper49(wy)
        if wy.legit then 
            return wy.cameraCF,wy.look;end;
        return CFrame.lookAt(wy.rootCF.Position,wy.rootCF.Position+wy.context.forward),wy.context.forward;
    end;
    local function selectDiveDirection50(xy)
        local qy=xy.sides;
        if qy then 
        else 
            local gy,Sy,jy,Wy=-math.huge,"R",math.huge,"L";
            for ty,cy in j,nil,nil do 
                ty=Modules.Dive.GetWorldDirection(Modules.Dive.GetDirectionChoiceByName(cy),xy.cameraCF,xy.look):Dot(xy.context.right);
                if ty>gy then 
                    gy,Sy=ty,cy;
                else end;
                if ty<jy then 
                    jy,Wy=ty,cy;
                else end;end;
            qy={Wy,Sy};
            xy.sides=qy;end;
        return qy;
    end;
    local function keeperHelper51(qy)
        if qy.legit then 
            return selectDiveDirection50(qy);end;
        local gy=S[(context.Settings).KeeperDiveFilter];
        if gy then 
            return gy;end;
        if (context.Settings).KeeperBackRecovery then 
            if not(qy.ownThrow)then 
                local gy,Sy=qy.state.Position,qy.rootCF.Position;
                if(gy-Sy):Dot(qy.context.forward)<-1 then 
                    return g;elseif gy.Y-Sy.Y>Modules.Hitboxes.AirReceive.Size.Y*0.5 then 
                    return g;elseif qy.eta then 
                    if qy.eta<=Constants.UrgentShotSeconds then 
                        return g;end;
                end;end;end;
        return q;
    end;
    local function selectDiveDirection52(gy,Sy,jy,Wy)
        local ty,cy=keeperHelper49(gy);
        local Cy=Modules.Dive.GetDirectionChoiceByName(Wy);
        return{kind=Sy,delay=jy,name=Wy,choice=Cy,direction=Modules.Dive.GetWorldDirection(Cy,ty,cy),origin=Sy=="JUMP_DIVE"and keeperHelper40(gy,jy,State.queueEstimate)or keeperHelper38(gy,jy),basis=ty,queueDelay=State.queueEstimate};
    end;
    local function keeperHelper53(K,gy)
        if K.kind=="HOLD"then 
            return-10;end;
        local Sy=K.kind=="JUMP_DIVE"and 2 or(K.kind=="JUMP"and 0.9 or 1);
        return(if K.name=="B"then Sy+0.18 else if K.name=="LB"then Sy+0.18 else if K.name=="RB"then Sy+0.18 else Sy)+K.delay*0.8-gy.clearance*0.7+gy.time*0.05;
    end;
    local function keeperHelper54(gy,Sy)
        local jy=gy.lead or 0;
        local Wy=Modules.Assist.GetAssist(jy>0 and gy.source or gy.state,gy.world,{CFrame=Sy.origin,Position=Sy.origin.Position,Parent=gy.character},Sy.direction,gy.at+Sy.delay-jy);
        if not(Wy)then 
            return nil;end;
        Wy=table.clone(Wy);
        if Sy.kind=="DIVE"then 
            if Sy.delay==0 then 
                Modules.Assist.DropBlockedLaunchYaw(gy.root,Sy.direction,Wy);end;end;
        return Wy;
    end;
    local function keeperHelper55(Sy,jy,Wy,ty,cy,Cy)
        local Fy=Cy or(selectDiveDirection52(Sy,jy,Wy,ty));
        Fy.useAssist=false;
        local Dy;
        if Cy then 
            Dy=Fy.rawContact;
            Fy.rawContact=nil;
        else 
            Dy=keeperHelper48(Sy,Fy,cy,false);
            if jy=="DIVE"then 
                if Wy==0 then 
                    Sy.immediate=Sy.immediate or{};
                    Sy.immediate[ty]=Dy or false;end;end;end;
        Wy=nil;
        if Dy then 
            if Dy.time then 
                Fy.contact=Dy;
                Fy.score=keeperHelper53(Fy,Dy);
                Wy=Fy;
            else end;
        else end;
        Cy=Dy and Dy.miss<=Constants.AssistReachLimit and keeperHelper54(Sy,Fy);
        if Cy then 
            jy=table.clone(Fy);
            jy.assist=Cy;
            jy.useAssist=true;
            ty=keeperHelper48(Sy,jy,cy,true);
            if ty then 
                jy.contact=ty;
                jy.score=keeperHelper53(jy,ty);
                Wy=if Wy then if Sy.legit then jy else if jy.score<Wy.score-0.001 then jy else Wy else jy;
            else 
                Wy=if Sy.legit then nil else Wy;end;
        else end;
        return Wy;
    end;
    local function keeperHelper56(jy,Wy)
        if jy.score~=Wy.score then 
            return jy.score<Wy.score;end;
        if jy.contact.time~=Wy.contact.time then 
            return jy.contact.time<Wy.contact.time;end;
        return(jy.name or jy.kind)<(Wy.name or Wy.kind);
    end;
    local function keeperHelper57(Wy,ty)
        local cy,Cy=Wy.rawMiss+(Wy.kind=="JUMP_DIVE"and 0.1 or 0)+Wy.delay*0.2,ty.rawMiss+(ty.kind=="JUMP_DIVE"and 0.1 or 0)+ty.delay*0.2;
        if cy~=Cy then 
            return cy<Cy;end;
        return Wy.name<ty.name;
    end;
    local function keeperHelper58(ty,cy,Cy)
        local Fy,Dy,Ny,My=Modules.Hitboxes.AirReceive,Modules.Assist.Constants and Modules.Assist.Constants.MaximumExtraReachStuds,Modules.Dive.GetDistance(ty.character),Modules.Contacts.Constants.ContactPadding or 1.25;
        local sy=keeperHelper2(Dy);
        if(if sy then Dy<0 else not sy)or not keeperHelper2(Ny)or Ny<0 or not keeperHelper2(My)then 
            return true;elseif My<0 then 
            return true;elseif keeperHelper2(ty.radius)then 
            if ty.radius<=0 then 
                return true;elseif keeperHelper2(Cy)then 
                if Cy<=0 then 
                    return true;elseif keeperHelper3(ty.rootCF.Position)then 
                    if keeperHelper3(ty.movementVelocity)then 
                        if Fy then 
                            if keeperHelper3(Fy.Size)then 
                                if Fy.Size.X<=0 then 
                                    return true;elseif Fy.Size.Y<=0 then 
                                    return true;elseif Fy.Size.Z<=0 then 
                                    return true;elseif typeof(Fy.CFrameOffset)~="CFrame"then 
                                    return true;elseif keeperHelper3(Fy.CFrameOffset.Position)then 
                                    if#cy<2 then 
                                        return true;end;
                                else 
                                    return true;
                                end;
                            else 
                                return true;end;
                        else 
                            return true;end;
                    else 
                        return true;end;
                else 
                    return true;
                end;
            else 
                return true;
            end;
        else 
            return true;
        end;
        My=math.max(1.25,My,ty.radius*2);
        local Yy,Qy=Ny+Dy+(Fy.Size+Vector3.new(My,My,My)).Magnitude*0.5+Fy.CFrameOffset.Position.Magnitude+Modules.Dive.Constants.SaveReachStuds+0.05,ty.rootCF.Position;
        Ny=Qy+ty.movementVelocity*Cy;
        if keeperHelper2(Yy)then 
            if not(keeperHelper3(Ny))then 
                return true;end;
        else 
            return true;end;
        ty,Dy,Fy,sy=math.huge,-math.huge,math.huge;
        sy=-math.huge;
        for Cy,My in cy,nil,nil do 
            Cy=My.p;
            if not(keeperHelper3(Cy))then 
                return true;end;
            ty,Dy,Fy=math.min(ty,Cy.X),math.max(Dy,Cy.X),math.min(Fy,Cy.Z);
            sy=math.max(sy,Cy.Z);end;
        return not(Dy<math.min(Qy.X,Ny.X)-Yy or ty>math.max(Qy.X,Ny.X)+Yy or sy<math.min(Qy.Z,Ny.Z)-Yy or Fy>math.max(Qy.Z,Ny.Z)+Yy);
    end;
    local function selectDiveDirection59(cy,Cy,Fy)
        local Dy,Ny=Modules.Hitboxes.AirReceive,Modules.Assist.Constants or{};
        local My,sy,Yy=Modules.Dive.GetDistance(cy.character)+(Ny.MaximumExtraReachStuds or 0),math.max(1.25,Modules.Contacts.Constants.ContactPadding or 1.25,cy.radius*2),Dy.CFrameOffset.Position;
        local Qy,Hy=Vector2.new(Dy.Size.X+sy,Dy.Size.Z+sy).Magnitude*0.5+Vector2.new(Yy.X,Yy.Z).Magnitude+Modules.Dive.Constants.SaveReachStuds+0.55+cy.movementVelocity.Magnitude*0.4,math.sin(math.rad(math.clamp(Ny.MaximumYawDegrees or 90,0,90)));
        if keeperHelper2(Qy)then 
            if keeperHelper2(My)then 
                if not(keeperHelper2(Hy))then 
                    return Cy;end;
            else 
                return Cy;end;
        else 
            return Cy;end;
        Dy,Ny,Yy=keeperHelper1(cy.rootCF.Position),keeperHelper49(cy);
        cy={};
        for Ty,yy in Cy,nil,nil do 
            Ty=keeperHelper1(Modules.Dive.GetWorldDirection(Modules.Dive.GetDirectionChoiceByName(yy),Ny,Yy));
            sy=Ty.Magnitude<0.001;
            if sy then 
                table.insert(cy,yy);
            else 
                Ty=Ty.Unit;
                for Cy,Ny in Fy,nil,nil do 
                    Cy=keeperHelper1(Ny.p)-Dy;
                    Ny=math.clamp(Cy:Dot(Ty),0,My);
                    if(Cy-Ty*Ny).Magnitude<=Qy+Ny*Hy then 
                        sy=true;
                        break;end;end;
                if sy then 
                    table.insert(cy,yy);end;end;end;
        return cy;
    end;
    local function keeperHelper60(cy,Cy)
        local Fy=cy.airborne and math.max(cy.floor-cy.cf.Position.Y,cy.velocity.Y*Cy-0.5*cy.gravity*Cy*Cy)or 0;
        return cy.cf+cy.horizontal*Cy+Vector3.new(0,Fy,0);
    end;
    local function keeperHelper61(Cy,Fy,Dy,Ny,My)
        if Fy==Cy.character then 
            return nil;elseif Fy.Parent then 
            if Modules.Motion.GetContext(Fy)~=Modules.Motion.GetContext(Cy.character)then 
                return nil;end;
        else 
            return nil;
        end;
        local sy,Yy=Fy:FindFirstChildOfClass("Humanoid"),type(Modules.Motion.GetQueryRoot)=="function"and Modules.Motion.GetQueryRoot(Fy)or Fy:FindFirstChild("HumanoidRootPart");
        if sy then 
            if sy.Health<=0 then 
                return nil;elseif Yy then 
                if not(Yy.Parent)then 
                    return nil;end;
            else 
                return nil;
            end;
        else 
            return nil;end;
        Dy=Dy or Modules.Actors.GetFromCharacter(Fy);
        if Modules.Ragdoll.IsActorRagdolled(Dy,Fy)then 
            return nil;end;
        local Qy,Hy=Modules.Motion.GetCFrame(Fy),Modules.Motion.GetVelocity(Fy)or Yy.AssemblyLinearVelocity;
        if typeof(Qy)~="CFrame"then 
            return nil;elseif keeperHelper3(Qy.Position)then 
            if not(keeperHelper3(Hy))then 
                return nil;end;
        else 
            return nil;
        end;
        local yy=Modules.Controllers.GetHumanoidState(Fy,sy);
        local Ly,_y=yy==Enum.HumanoidStateType.Jumping or yy==Enum.HumanoidStateType.Freefall,Modules.Grounding.GetStandingY(sy,Yy);
        _y=if keeperHelper2(_y)then _y else Qy.Position.Y;
        yy={cf=Qy,velocity=Hy,horizontal=keeperHelper1(Hy),floor=_y,airborne=Ly,gravity=math.max(0,Cy.gravity)};
        local vy,ry,Gy=Ly and keeperHelper39({receiveAirborne=true,rootCF=Qy,velocity=Hy,floorY=_y,gravity=yy.gravity})or 0,Modules.Hitboxes.ExtendToFeet(Modules.Hitboxes.Receive,sy,Yy),Ly and Modules.Hitboxes.ExtendToFeet(Modules.Match.IsGoalkeeperCharacter(Fy)and Modules.Hitboxes.GoalkeeperAirReceive or Modules.Hitboxes.AirReceive,sy,Yy)or nil;
        Fy=Gy or ry;
        s.CFrame=Qy;
        Hy,Ly,sy=Dy and keeperHelper2(Dy.UserId)and Dy.UserId==Cy.lastKickerUserId and Modules.Hitboxes.ContainsPoint(s,Fy,Ny[1].p),Fy.Size.Magnitude*0.5+Fy.CFrameOffset.Position.Magnitude,keeperHelper60(yy,My).Position;
        local E,Dy,_y,fy,Vy=math.min(Qy.Position.X,sy.X)-Ly,math.max(Qy.Position.X,sy.X)+Ly,math.min(Qy.Position.Z,sy.Z)-Ly,math.max(Qy.Position.Z,sy.Z)+Ly,false;
        for sy=2,#Ny,1 do 
            Fy,Cy=Ny[sy-1],Ny[sy];
            if Fy.t>=My then 
                break;end;
            if math.max(Fy.p.X,Cy.p.X)>=E and math.min(Fy.p.X,Cy.p.X)<=Dy and math.max(Fy.p.Z,Cy.p.Z)>=_y and math.min(Fy.p.Z,Cy.p.Z)<=fy then 
                Vy=true;
                break;end;end;
        if not(Vy)then 
            return nil;end;
        for sy=2,#Ny,1 do 
            Cy,_y=Ny[sy-1],Ny[sy];
            if Cy.t>=My then 
                break;end;
            E,sy=Cy.t,math.min(My,_y.t);
            while E<sy do 
                Qy=Gy~=nil and E<vy;
                Yy,Ly,Fy=Qy and math.min(sy,vy)or sy,Qy and Gy or ry,_y.t-Cy.t;
                local Ny,sy,ry,Gy=Cy.p:Lerp(_y.p,(E-Cy.t)/Fy),Cy.p:Lerp(_y.p,(Yy-Cy.t)/Fy),keeperHelper60(yy,E),keeperHelper60(yy,Yy);
                s.CFrame=Gy;
                if Hy then 
                    Hy=Modules.Hitboxes.ContainsPoint(s,Ly,sy);
                else 
                    Dy=Modules.Hitboxes.GetSegmentEnterAlpha(s,Ly,Ny+Gy.Position-ry.Position,sy);
                    if keeperHelper2(Dy)then 
                        if Dy>=0 then 
                            if Dy<=1 then 
                                fy=E+(Yy-E)*Dy;
                                if fy<My then 
                                    if Qy then 
                                        if fy<vy then 
                                            return fy;end;
                                    else 
                                        return fy;end;end;end;end;end;end;
                E=Yy;end;end;
        return nil;
    end;
    local function keeperHelper62(E)
        if E.lockChecked then 
            return E.lockTime;end;
        E.lockChecked=true;
        if E.source then 
            if type(Modules.VolleyLock.Evaluate)~="function"then 
                return nil;end;
        else 
            return nil;end;
        local Ty;
        for Cy,Fy in (context.Players):GetPlayers()do 
            Cy=Fy.Character;
            if Fy~=(context.Player)then 
                if Cy then 
                    if Cy.Parent then 
                        if keeperHelper23(Fy,Cy)then 
                            local Dy,Ny=pcall(Modules.VolleyLock.Evaluate,E.source,E.world,Cy,E.at,nil,Modules.Teams.GetActorTeamName(Fy));
                            Ty=if Dy then if type(Ny)=="table"then if keeperHelper2(Ny.ApproachSeconds)then if Ny.ApproachSeconds<(Ty or math.huge)then Ny.ApproachSeconds else Ty else Ty else Ty else Ty;
                        else end;
                    else end;
                else end;
            else end;end;
        local Cy=State.lockThreat;
        if Ty then 
            State.lockThreat={flightKey=E.flightKey,endsAt=E.at+Ty};
        else 
            Ty=if Cy then if Cy.flightKey==E.flightKey then if Cy.endsAt>E.at then Cy.endsAt-E.at else Ty else Ty else Ty;end;
        E.lockTime=Ty;
        return Ty;
    end;
    local function keeperHelper63(Ty,Cy,Fy)
        local Dy=math.min(Constants.PredictionHorizon,Ty.pass and Ty.eta or Fy[#Fy].t);
        if Ty.receiverChecked and (Ty.receiverHorizon or 0)>=Dy-1e-6 then
            return Ty.receiverTime;end;
        -- Contact samples usually stop at goal minus save reserve (or the Dive
        -- window). A receiver in that final interval still completes the pass.
        if Dy>Fy[#Fy].t+1e-6 then Fy=keeperHelper44(Ty,Dy)end;
        Ty.receiverUserId=nil;
        if Dy<=0 then 
            return nil;elseif Modules.Motion.GetContext(Ty.character)==nil then 
            return nil;
        end;
        local Ny,My={};
        local function sy(Yy,Qy)
            if Yy then 
                if Yy==Ty.character then 
                    return;elseif Ny[Yy]then 
                    return;
                end;
            else 
                return;end;
            Ny[Yy]=true;
            local Ny,Hy=pcall(keeperHelper61,Ty,Yy,Qy,Fy,My and math.min(Dy,My)or Dy);
            if Ny then 
                if Hy then 
                    My=Hy;
                    local actor=Qy or Modules.Actors.GetFromCharacter(Yy);
                    Ty.receiverUserId=actor and actor.UserId;
                end;end;
        end;
        local function cy(Fy)
            if not(Fy)then 
                return;end;
            for Dy,Dy in Fy:GetChildren()do 
                if Dy:IsA("Model")then 
                    sy(Dy);end;end;
        end;
        for Fy,Fy in (context.Players):GetPlayers()do 
            sy(Fy.Character,Fy);end;
        Cy=(context.World):FindFirstChild("Characters");
        cy(Cy);
        cy(Cy and Cy:FindFirstChild("Players"));
        cy(Cy and Cy:FindFirstChild("NPCs"));
        Ty.receiverHorizon=Dy;
        Ty.receiverChecked=true;
        Ty.receiverTime=My;
        return My;
    end;
    local function keeperHelper64(cy,Cy,Fy)
        -- All save candidates, including the optional last-chance search, need
        -- a real swept native contact. A closest point/animation is not a catch.
        if not Cy or not Cy.contact or not keeperHelper2(Cy.contact.time)
            or Cy.contact.time<0 or not keeperHelper2(cy.eta)
            or Cy.contact.time>=cy.eta-saveReserve(cy)then return false end;
        if cy.flickControlUntil then 
            if cy.at<cy.flickControlUntil then 
                if cy.eta>Constants.UrgentShotSeconds then 
                    if Cy.contact.time>Constants.FlickContactLimit then 
                        return false;end;end;end;end;
        local Dy,Ny=keeperHelper63(cy,Cy,Fy),(cy.intercept or cy.loose or cy.pass or cy.flick)and Constants.WaitContactOrderMarginSeconds or 0;
        if cy.pass and keeperHelper2(Dy)and Dy<=cy.eta then
            cy.passReceiveBeforeGoal=true;
            noteSave('pass reaches receiver before goal: no interception Dive',cy,Cy);
            return false;
        end;
        if Dy then 
            if Dy<=Cy.contact.time+Ny then 
                return false;end;end;
        Dy,Fy=pcall(keeperHelper62,cy);
        if Dy then 
            if Fy then
                if cy.pass and keeperHelper2(Fy)and Fy<=cy.eta then
                    cy.passLockBeforeGoal=true;
                    noteSave('pass reaches Volley receiver before goal: no interception Dive',cy,Cy);
                    return false;
                end;
                if Fy<=Cy.contact.time+Constants.LockContactMarginSeconds then 
                    return false;end;end;end;
        if cy.intercept and(Cy.kind=="DIVE"or Cy.kind=="JUMP_DIVE")then 
            if Cy.contact.time-Cy.delay>Constants.CatchWindowSeconds then 
                return false;end;end;
        if cy.intercept or cy.loose then 
            if Cy.contact.clearance<Constants.InterceptMinimumClearance then 
                return false;end;
            if Cy.kind=="JUMP"or Cy.kind=="JUMP_DIVE"then 
                if Cy.contact.time>Constants.WaitForecastSeconds then 
                    return false;end;end;
            Dy,Fy=Modules.Physics.GetStateAtTime(cy.state,cy.at+Cy.contact.time,cy.world,{}),keeperHelper24(cy.context);
            if Dy.Velocity:Dot(cy.context.forward)>2 then 
                return false;elseif(Dy.Position-cy.context.goal.Position):Dot(cy.context.forward)<keeperHelper22(cy.context,cy.context.forward)then 
                return false;elseif Fy then 
                if not(keeperHelper25(Fy,Dy.Position))then 
                    return false;end;
            end;end;
        return true;
    end;
    local function keeperHelper65(Cy,Fy,Dy)
        table.sort(Cy,keeperHelper56);
        for Ny,Ny in Cy,nil,nil do 
            if keeperHelper64(Fy,Ny,Dy)then 
                return Ny;end;end;
        return nil;
    end;
    local function keeperHelper66(Fy,Dy)
        return Dy and Dy.character==Fy.character and Dy.root==Fy.root and Dy.ballId==Fy.ballId and Dy.flightKey==Fy.flightKey and Dy.world==Fy.world and Dy.goal==Fy.context.goal and Dy.team==Fy.context.team and keeperHelper32(Dy.trajectory,Fy.sourceTrajectory);
    end;
    local function keeperHelper67(Dy,Ny,My)
        if not(keeperHelper66(Dy,State.keeperWait))then 
            State.keeperWait=nil;end;
        if not Ny or Ny.kind~="DIVE"then 
            return Ny;elseif Ny.delay~=0 then 
            return Ny;
        end;
        local Cy,sy=Constants.WaitLaunchReserveSeconds,math.max(Dy.readClock,os.clock());
        if Dy.eta<=Constants.WaitUrgentGoalSeconds then 
            return Ny;elseif Ny.contact.time<=Cy then 
            return Ny;elseif State.keeperWait then 
            if sy>=State.keeperWait.deadline-Constants.WaitMinimumSeconds then 
                return Ny;end;
        end;
        local Yy=keeperHelper63(Dy,Ny,My);
        -- Even a verified contact at the tail of a Dive is not a reason to
        -- launch now. Search delayed native contacts for shots as well as passes.
        -- If none remains safe, Hy below preserves the immediate plan.

        local Qy=math.min(0.12,Ny.contact.clearance);
        local function Hy(yy)
            local Ly=keeperHelper55(Dy,"DIVE",yy,Ny.name,My);
            if Ly then 
                if Ly.contact.clearance>=Qy then 
                    if keeperHelper64(Dy,Ly,My)then 
                        return Ly;end;end;end;
            return nil;
        end;
        Yy=State.keeperWait;
        if Yy then 
            local My=Yy.deadline-Dy.readClock;
            local Qy=My>Constants.WaitMinimumSeconds and My>sy-Dy.readClock and Hy(My);
            if Qy then 
                return Qy;end;end;
        local My,Qy;
        for yy=#c,1,-1 do 
            if c[yy]<Dy.eta-saveReserve(Dy)-Cy then 
                My=Hy(c[yy]);
                if My then 
                    Qy=yy;
                    break;end;
            else end;end;
        if not(My)then 
            return Ny;end;
        local yy=My.delay-Cy;
        yy=if Yy then math.min(yy,Yy.deadline-Dy.readClock)else yy;
        if yy<=Constants.WaitMinimumSeconds then 
            return Ny;elseif yy<=sy-Dy.readClock then 
            return Ny;
        end;
        Cy=Hy(yy);
        if Cy then 
        else 
            for My=Qy-1,1,-1 do 
                if c[My]<=yy+1.0E-6 then 
                    Cy=Hy(c[My]);
                    if Cy then 
                        break;end;
                else end;end;end;
        if Cy then 
            if Cy.delay<=Constants.WaitMinimumSeconds then 
                return Ny;elseif Cy.delay<=sy-Dy.readClock then 
                return Ny;
            end;
        else 
            return Ny;end;
        sy=Dy.readClock+Cy.delay;
        if sy<=os.clock()+Constants.WaitMinimumSeconds then 
            return Ny;end;
        if State.keeperWait then 
            State.keeperWait.deadline=math.min(State.keeperWait.deadline,sy);
        else 
            State.keeperWait={character=Dy.character,root=Dy.root,ballId=Dy.ballId,flightKey=Dy.flightKey,world=Dy.world,goal=Dy.context.goal,team=Dy.context.team,trajectory=Dy.sourceTrajectory,deadline=sy};end;
        return Cy;
    end;
    local urgentCommit=(function()
return function(frame,plan,now,urgentSeconds,reserve)
 if not frame.goalPosition or frame.miss or frame.loose or frame.intercept then return false end
 if not plan or plan.kind~='DIVE'or plan.delay~=0 or not plan.contact then return false end
 if type(frame.eta)~='number'or frame.eta~=frame.eta or frame.eta<=0 then return false end
 local elapsed=math.max(0,now-frame.readClock)
 local remaining=frame.eta-elapsed
 -- This only removes optional waiting from an already verified immediate dive.
 -- Native reach, receiver order, obstruction and cooldown gates remain intact.
 return remaining>0 and remaining<=urgentSeconds+reserve
  and type(plan.contact.time)=='number'and plan.contact.time-elapsed<=Constants.WaitLaunchReserveSeconds
end

end)()
    local function keeperHelper68(Cy,Dy,Ny)
        if urgentCommit(Cy,Dy,os.clock(),Constants.UrgentShotSeconds,saveReserve(Cy))then
            State.keeperWait=nil;noteSave('urgent verified dive: no optional wait',Cy,Dy);
            return Dy;
        end;
        local My,sy=pcall(keeperHelper67,Cy,Dy,Ny);
        if My then return sy end;
        State.lastTimingError=tostring(sy)
        State.nextPlanAt=0
        noteSave('Dive timing calculation failed; replanning',Cy,Dy)
        local retry=table.clone(Dy);retry.delay=Constants.SampleStep
        return retry;
    end;
    local function keeperHelper69(Fy,Dy)
        local Ny,My={kind="HOLD",delay=0};
        if State.ownedMove then 
            My=table.clone(Fy);
            My.movementVelocity=Vector3.zero;
        else 
            My=Fy;end;
        Fy=keeperHelper48(My,Ny,Dy,true);
        if not Fy then 
            return nil;end;
        Ny.contact=Fy;
        if not keeperHelper64(My,Ny,Dy)then return nil end;
        Ny.score=keeperHelper53(Ny,Fy);
        return Ny;
    end;
    local function keeperHelper70(Dy,Ny)
        local My=math.max(Dy:Dot(Ny),0);
        return(Dy-Ny*My).Magnitude<=Constants.ClaimSideReach+My*Constants.ClaimYawReach;
    end;
    local function selectDiveDirection71(Ny)
        local My=keeperHelper44(Ny,Constants.PredictionHorizon);
        local sy=keeperHelper69(Ny,My);
        if sy and sy.contact.time<=Constants.ClaimHoldSeconds then 
            return sy;elseif os.clock()<State.nextActionAt then 
            return sy;
        end;
        local Yy,Qy=Ny.context,Ny.rootCF.Position;
        local Hy,yy,Ly,_y,vy,ry=keeperHelper1(Ny.state.Position-Qy),keeperHelper1(Ny.settle-Qy),keeperHelper22(Yy,Yy.forward),keeperHelper24(Yy),{},S[(context.Settings).KeeperDiveFilter]or((context.Settings).KeeperBackRecovery and not Ny.ownThrow and g or q);
        for q,g in ry,nil,nil do 
            q=Modules.Dive.GetDirectionChoiceByName(g);
            local S=(Yy.forward*q.Forward+Yy.right*q.Right).Unit;
            if keeperHelper70(Hy,S)or keeperHelper70(yy,S)then 
                q=Modules.Dash.GetBoundaryClearedTravel(Ny.root,S,Modules.Dive.GetDistance(Ny.character),Ny.rootCF);
                local Fy=Qy+S*q;
                if(Fy-Yy.goal.Position):Dot(Yy.forward)>=Ly and(if _y then keeperHelper25(_y,Fy)else not _y)then 
                    local S=keeperHelper55(Ny,"DIVE",0,g,My,nil);
                    if S then 
                        if keeperHelper1(keeperHelper42(Ny,S,S.contact.time).Position-Qy).Magnitude<=q+0.5 then 
                            table.insert(vy,S);end;end;end;end;end;
        return keeperHelper65(vy,Ny,My)or sy;
    end;
    local function keeperHelper72(g,S)
        if S.kind~="DIVE"then 
            local Fy=Modules.Hitboxes.GoalkeeperAirReceive;
            local Ny=Modules.Physics.GetStateAtTime(g.state,g.at+S.contact.time,g.world,{}).Position.Y-(g.rootCF.Position.Y+Fy.CFrameOffset.Y+Fy.Size.Y*0.5);
            Fy=if Ny>0 then if g.gravity>0 then(g.jumpSpeed-math.sqrt(math.max(0,g.jumpSpeed^2-2*g.gravity*Ny)))/g.gravity else 0 else 0;
            if S.contact.time<=math.max(g.legitCommit,Constants.LegitJumpLead,S.queueDelay+Fy+Constants.LegitTravelMargin)then 
                return S;end;
            return nil;end;
        local Fy=(Modules.Physics.GetStateAtTime(g.state,g.at+S.contact.time,g.world,{}).Position-S.origin.Position):Dot(keeperHelper41(S));
        local k=Modules.Dive.GetCurveSecondsForTravel(math.max(Fy-Constants.LegitReachSlack,0),Modules.Dive.GetDistance(g.character));
        if g.legitCommit==0 then 
            if g.woodwork then 
                if g.at+S.contact.time>g.woodwork-Constants.GoalMarginSeconds then 
                    return nil;end;end;end;
        if S.contact.time<=math.max(g.legitCommit,k+Constants.LegitTravelMargin)then 
            return S;end;
        return nil;
    end;
    local function keeperHelper73(S,k)
        if not(context.Settings).KeeperTryEveryShot or S.intercept or S.loose
            or not keeperHelper2(S.eta)or S.eta>Constants.TryDiveSeconds then return nil end;
        local best;
        for _,name in keeperHelper51(S)do
            local plan=selectDiveDirection52(S,"DIVE",0,name);
            local contact=S.immediate and S.immediate[name];
            if not contact or not keeperHelper2(contact.time)then
                contact=keeperHelper48(S,plan,k,true);
            end;
            if contact and keeperHelper2(contact.time)then
                plan.contact=contact;plan.try=true;
                if keeperHelper64(S,plan,k)then
                    plan.score=keeperHelper53(plan,contact);
                    if not best or plan.score<best.score then best=plan end;
                end;
            end;
        end;
        -- No speculative post reaction: even this extra search needs a catch.
        return best;
    end;
    local function keeperHelper74(E,k,wy)
        local Fy,Ny={},(context.Settings).KeeperHighBallJumps and not State.jump and E.landed and os.clock()>=State.nextJumpAt and E.jumpSpeed>0;
        if Ny then 
            local My,sy={kind="JUMP",delay=0,queueDelay=State.queueEstimate};
            if E.legit then 
                if State.ownedMove then 
                    local Yy=table.clone(E);
                    Yy.movementVelocity=Vector3.zero;
                    sy=Yy;
                else 
                    sy=E;end;
            else 
                sy=E;end;
            local Yy=keeperHelper48(sy,My,k,true);
            if Yy then 
                My.contact=Yy;
                My.score=keeperHelper53(My,Yy);
                table.insert(Fy,My);end;end;
        if not(keeperHelper58(E,k,wy))then 
            return keeperHelper65(Fy,E,k);end;
        local z=keeperHelper51(E);
        local Wy,My=pcall(selectDiveDirection59,E,z,k);
        z=if Wy then My else z;
        for ty,sy in z,nil,nil do 
            ty=keeperHelper55(E,"DIVE",0,sy,k,nil);
            if ty then 
                table.insert(Fy,ty);end;end;
        if#Fy>0 then 
            if E.legit then 
                table.sort(Fy,keeperHelper56);
                for Sy,Sy in Fy,nil,nil do 
                    if keeperHelper64(E,Sy,k)then 
                        E.legitHold=true;
                        if keeperHelper72(E,Sy)then 
                            return Sy;end;
                        if Sy.kind=="DIVE"then 
                            break;end;end;end;
                if E.legitHold then 
                    return nil;end;
            else 
                My=keeperHelper65(Fy,E,k);
                if My then 
                    return keeperHelper68(E,My,k);end;end;
            local q,Sy=pcall(keeperHelper62,E);
            if q then 
                if Sy then 
                    return nil;end;end;
            table.clear(Fy);end;
        if E.intercept then 
            return nil;end;
        local q={};
        local function s(Sy,ty,My)
            if ty>=wy-0.005 then 
                return;end;
            local wy=selectDiveDirection52(E,Sy,ty,My);
            Sy=keeperHelper48(E,wy,k,false);
            if Sy then 
                wy.rawMiss=Sy.miss;
                wy.rawContact=Sy;
                table.insert(q,wy);end;
        end;
        for wy,wy in z,nil,nil do 
            for z,z in W,nil,nil do 
                s("DIVE",z,wy);end;
            if Ny and (context.Settings).KeeperJumpThenDive and not E.legit then 
                for W,W in t,nil,nil do 
                    s("JUMP_DIVE",State.queueEstimate+W,wy);end;end;end;
        table.sort(q,keeperHelper57);
        for W,t in q,nil,nil do 
            if W>Constants.MaxFinalCandidates then 
                break;end;
            Wy=keeperHelper55(E,t.kind,t.delay,t.name,k,t);
            if Wy then 
                table.insert(Fy,Wy);end;end;
        return keeperHelper65(Fy,E,k);
    end;
    local function keeperHelper75(W)
        local t=math.min(Constants.PredictionHorizon,W.eta-saveReserve(W));
        if t<=1.0E-4 then 
            return nil;end;
        local s=keeperHelper44(W,t);
        local z=keeperHelper69(W,s);
        if z then 
            return z;end;
        if State.jump then 
            if not((context.Settings).KeeperJumpThenDive)then 
                return nil;end;end;
        W.legitHold=nil;
        z=keeperHelper74(W,s,t);
        if z then 
            return z;elseif W.legitHold then 
            return z;
        end;
        if W.legit then 
            if W.miss then 
                if W.legitCommit==0 then 
                    return nil;end;end;end;
        return keeperHelper73(W,s);
    end;
    local function jumpLaunchWait(plan,queue,minimumAirAge)
        if plan.kind~="JUMP_DIVE"then return 0 end
        return math.max(0,(plan.delay or 0)-math.max(0,queue)-minimumAirAge)
    end
    local function requestJump76(S,W)
        local wait=jumpLaunchWait(W,State.queueEstimate or Constants.JumpQueueEstimate,Constants.JumpDiveMinimumAge)
        if wait>Constants.SampleStep then
            State.nextPlanAt=math.min(State.nextPlanAt,S.readClock+wait)
            State.allowPositioning=true;noteSave('waiting for planned jump takeoff',S,W);return false
        end

        local t=(context.Settings).KeeperHighBallJumps;
        local s=if t then W.kind=="JUMP_DIVE"and not (context.Settings).KeeperJumpThenDive else not t;
        if s then 
            return false;elseif keeperHelper19(S.character,S.humanoid)then 
            if keeperHelper7()then 
                return false;end;
        else 
            return false;
        end;
        if State.ownedMove then 
            keeperHelper9(true);
            State.nextPlanAt=0;
            return false;end;
        t=readFlightFrame37(S.character,S.root,S.humanoid);
        if not flightSaveAllowed(t,(context.Settings).KeeperReactToMisses)or not keeperModeAllows(context.Settings,t,'flight')then
            State.lastFrame=nil;State.nextPlanAt=0;noteSave('goal threat disappeared before jump',t);return false;
        end;
        if t then 
            if not(keeperHelper32(S.sourceTrajectory,t.sourceTrajectory))then 
                State.lastFrame=nil;
                State.nextPlanAt=0;
                return false;end;end;
        if if t then not t.eta else not t then 
            return false;elseif t.eta<=0 then 
            return false;elseif t.flightKey~=S.flightKey then 
            return false;elseif t.context.goal~=S.context.goal then 
            return false;elseif t.context.team~=S.context.team then 
            return false;elseif t.landed then 
            if t.jumpSpeed<=0 then 
                return false;elseif State.jump then 
                return false;elseif os.clock()<State.nextJumpAt then 
                return false;
            end;
        else 
            return false;
        end;
        S=nil;
        if W.kind=="JUMP_DIVE"then 
            if not(table.find(keeperHelper51(t),W.name))then 
                return false;end;
            S=selectDiveDirection52(t,"JUMP_DIVE",W.delay,W.name);
            if W.useAssist then 
                S.assist=keeperHelper54(t,S);end;
        else 
            S={kind="JUMP",delay=0,queueDelay=State.queueEstimate};end;
        s=math.min(Constants.PredictionHorizon,t.eta-saveReserve(t));
        if s<=1.0E-4 then 
            return false;end;
        W=keeperHelper44(t,s);
        S.contact=keeperHelper48(t,S,W,true);
        if S.contact then 
            if not(keeperHelper64(t,S,W))then 
                return false;end;
        else 
            return false;end;
        if S.kind=="JUMP"and S.contact.time>Constants.WaitLaunchReserveSeconds then
            -- A future contact on the descending half of a jump can be caught
            -- by a later takeoff. Validate that alternative in native physics.
            for _,wait in {.18,.1,.05}do
                if wait<S.contact.time-Constants.WaitLaunchReserveSeconds then
                    local later={kind="JUMP",delay=0,queueDelay=(State.queueEstimate or Constants.JumpQueueEstimate)+wait}
                    later.contact=keeperHelper48(t,later,W,true)
                    if later.contact and keeperHelper64(t,later,W)then
                        State.nextPlanAt=math.min(State.nextPlanAt,t.readClock+wait)
                        State.allowPositioning=true
                        noteSave('later high-ball jump has verified contact',t,later)
                        return false
                    end
                end
            end
        end
        W=Modules.Controllers.CreateNativeJumpImpulseReader(t.character);
        if keeperHelper19(t.character,t.humanoid)then 
            if keeperHelper20(t.character,t.root)then 
                return false;elseif keeperHelper7()then 
                return false;elseif State.jump then 
                return false;elseif os.clock()<State.nextJumpAt then 
                return false;elseif not(Modules.Controllers.IsLanded(t.character,t.humanoid))then 
                return false;
            end;
        else 
            return false;end;
        local s,z=pcall(Modules.Movement.Jump);
        State.nextJumpAt=os.clock()+Constants.JumpRetrySeconds;
        if if s then not z else not s then 
            if not(keeperHelper7())then 
                pcall(Modules.Movement.ReleaseJump);end;
            return false;end;
        State.jump={phase="QUEUED",requested=os.clock(),reader=W,character=t.character,root=t.root,initialY=t.root.Position.Y,flightKey=t.flightKey,latch=true,planned=S.kind,validationFrame=t};
        State.pending=nil;
        return true;
    end;
    local function keeperHelper77(W,t,s)
        local z=State.jump;
        if not(z)then 
            return false;end;
        if z.character~=W or not t.Parent then 
            keeperHelper17();
            State.jump=nil;
            return false;end;
        if z.phase=="QUEUED"then 
            local E=if z.reader then z.reader()else t.AssemblyLinearVelocity.Y>1 and t.Position.Y>z.initialY+0.035 and not Modules.Controllers.IsLanded(W,s);
            if E then 
                z.phase,z.launched="AIRBORNE",os.clock();
                State.queueEstimate=State.queueEstimate*0.7+math.clamp(z.launched-z.requested,0.015,0.2)*0.3;
                keeperHelper17();elseif z.reader and E==nil then 
                releaseQueuedJump18();elseif os.clock()-z.requested>Constants.JumpQueueTimeout then 
                releaseQueuedJump18();
            end;
            return true;end;
        if Modules.Controllers.IsLanded(W,s)then 
            keeperHelper17();
            State.jump=nil;end;
        return false;
    end;
    local function keeperHelper78(t)
        if not(keeperHelper19(t.character,t.humanoid))then 
            return;end;
        State.allowPositioning=false;
        if State.ownedMove then 
            local s=keeperHelper9(true);
            State.lastFrame=nil;
            State.nextPlanAt=0;
            if s then 
                return;end;end;
        local s=readFlightFrame37(t.character,t.root,t.humanoid);
        if(if s then not s.eta else not s)or s.eta<=0 or s.flightKey~=t.flightKey or s.root~=t.root or s.context.goal~=t.context.goal then 
            State.lastFrame=nil;
            State.nextPlanAt=0;
            return;end;
        if keeperHelper19(s.character,s.humanoid)then 
            if keeperHelper20(s.character,s.root)then 
                return;end;
        else 
            return;end;
        t=math.min(Constants.PredictionHorizon,s.eta-saveReserve(s));
        if t<=1.0E-4 or not keeperHelper69(s,keeperHelper44(s,t))then 
            State.lastFrame=nil;
            State.nextPlanAt=0;
            return;end;
        s.plannerAnchor=os.clock();
        State.lastFrame=s;
        State.nextPlanAt=math.min(State.nextPlanAt,keeperHelper34(s));
    end;
    local function keeperHelper79(s)
        local z=State.jump;
        if z then 
            if z.phase~="QUEUED"then 
                return false;end;
        else 
            return false;end;
        local E=(context.Settings).KeeperHighBallJumps;
        local k=if E then z.planned=="JUMP_DIVE"and not (context.Settings).KeeperJumpThenDive else not E;
        if k or Input:GetFocusedTextBox()~=nil or os.clock()<State.manualActionUntil or s~=nil and(s.phase~="MOVEMENT"or z.flightKey~=s.flightKey)then return true end;
        if s and z.validationFrame and(s.world~=z.validationFrame.world or keeperHelper33(z.validationFrame,s))then
            local humanoid=z.character and z.character:FindFirstChildOfClass("Humanoid");
            local current=humanoid and readFlightFrame37(z.character,z.root,humanoid);
            if not flightSaveAllowed(current,(context.Settings).KeeperReactToMisses)or not keeperModeAllows(context.Settings,current,'flight')then return true end;
            z.validationFrame=current;
        end;
        return false;
    end;
    local function keeperHelper80(z)
        local E;
        if z.reader then 
            E=z.reader();
        else 
            local k=z.character and z.character:FindFirstChildOfClass("Humanoid");
            E=z.root and z.root.Parent and k and keeperHelper2(z.initialY)and z.root.AssemblyLinearVelocity.Y>1 and z.root.Position.Y>z.initialY+0.035 and not Modules.Controllers.IsLanded(z.character,k);end;
        if State.jump~=z then 
            return;end;
        if E then 
            z.phase,z.launched="AIRBORNE",os.clock();
        else 
            releaseQueuedJump18();end;
    end;
    local function releaseQueuedJump81(E)
        pcall(keeperHelper10,E);
        if State.jump then 
            if State.jump.phase=="QUEUED"then 
                pcall(keeperHelper80,State.jump);end;end;
        pcall(keeperHelper17);
        if State.jump then 
            if State.jump.phase~="QUEUED"then 
                if not(State.jump.latch)then 
                    State.jump=nil;end;end;end;
        finishMotionLease15(true);
        keeperHelper13();
        if State.jumpBlockOwned then 
            State.jumpBlockOwned=not pcall(Modules.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",false);end;
        State.currentContext=nil;
        State.pending=nil;
        State.wasKeeper=false;
    end;
    local function keeperHelper82()
        return State.wasKeeper or State.motionLease~=nil or State.jump~=nil or State.ownedMove~=nil or State.recovery~=nil or State.jumpBlockOwned;
    end;
    local function keeperHelper83(E,k,wy,gy)
        local Sy=Modules.Controllers.GetMoveCommand(E);
        if not(keeperHelper3(Sy))then 
            return true,false;end;
        local jy=false;
        (context.Automation).keeperDiving=true;
        local Wy,ty=pcall(function()
            jy=true;
            Modules.Controllers.SetMoveCommand(E,k.direction);
            if Modules.Dive.GetDirectionChoice(Modules.Controllers.GetMoveCommand(E),wy,gy).Name~=k.choice.Name then 
                return false;end;
            return Modules.Role.Dive();
        end);
        (context.Automation).keeperDiving=false;
        if not(pcall(function()
            if jy then 
                if (context.Player).Character~=E then 
                    return;elseif not(E.Parent)then 
                    return;
                end;
            else 
                return;end;
            local wy=Modules.Controllers.GetMoveCommand(E);
            assert(keeperHelper3(wy));
            if wy.Magnitude>0.01 then 
                if wy.Unit:Dot(k.direction)>0.999 then 
                    Modules.Controllers.SetMoveCommand(E,Sy);end;end;
        end))then 
            State.failed=true;end;
        return Wy,ty==true;
    end;
    local commitWindowOpen=(function()
return function(frame,now)
 if not frame or type(frame.readClock)~='number'or type(now)~='number'then return false end
 local age=now-frame.readClock
 if age~=age or age<0 or age>.09 then return false end
 -- ETA already includes any Legit look-ahead; do not extend it again here.
 if frame.goalPosition and type(frame.eta)=='number'and frame.eta<math.huge then
  return frame.eta==frame.eta and frame.eta>age
 end
 return false
end

end)()
    local function keeperHelper84(k,wy)
        if keeperHelper19(k.character,k.humanoid)then 
            if wy.kind~="DIVE"then 
                return false;elseif wy.delay~=0 then 
                return false;elseif State.jump then 
                return false;elseif os.clock()-k.readClock>0.09 then 
                return false;elseif keeperHelper20(k.character,k.root)then 
                return false;elseif os.clock()<State.nextActionAt then 
                return false;elseif not(Modules.Role.IsGoalkeeper())then 
                return false;
            end;
        else 
            return false;end;
        keeperHelper9(true);
        local gy=readFlightFrame37(k.character,k.root,k.humanoid);
        if not flightSaveAllowed(gy,(context.Settings).KeeperReactToMisses)or not keeperModeAllows(context.Settings,gy,'flight')then
            State.nextPlanAt=0;noteSave('goal threat disappeared before native dive',gy);return false;
        end;
        if gy then 
            if not(keeperHelper32(k.sourceTrajectory,gy.sourceTrajectory))then 
                State.lastFrame=nil;
                State.nextPlanAt=0;
                return false;end;end;
        if gy then 
            if gy.legit then 
                if gy.eta then 
                    if gy.flightKey~=k.flightKey then 
                        return false;elseif gy.context.goal~=k.context.goal then 
                        return false;elseif gy.context.team~=k.context.team then 
                        return false;elseif not(table.find(keeperHelper51(gy),wy.name))then 
                        return false;
                    end;
                else 
                    return false;end;
            else 
                return false;end;
        else 
            return false;end;
        k=selectDiveDirection52(gy,"DIVE",0,wy.name);
        k.assist=keeperHelper54(gy,k);
        local Sy=math.min(Modules.Dive.Constants.SaveWindowSeconds,gy.eta-saveReserve(gy));
        if Sy<=1.0E-4 then 
            return false;end;
        local jy=keeperHelper44(gy,Sy);
        k.contact=keeperHelper48(gy,k,jy,true);
        if not k.contact then
            noteSave('native Dive has no confirmed contact',gy,k);return false;
        end;
        if not keeperHelper64(gy,k,jy)then
            noteSave('native Dive contact is blocked or too late',gy,k);return false;
        end;
        local timed=keeperHelper68(gy,k,jy)
        if timed.delay>0 then
            State.lastFrame=gy;State.nextPlanAt=math.min(keeperHelper34(gy),gy.readClock+timed.delay)
            State.allowPositioning=true;noteSave('waiting for verified native Dive launch',gy,timed);return false
        end
        if not commitWindowOpen(gy,os.clock())then
            State.nextPlanAt=0;noteSave('native save window expired during solve',gy);return false;
        end;
        Sy,wy=keeperHelper83(gy.character,k,gy.cameraCF,gy.look);
        if not Sy then 
            pcall(Modules.Role.Cleanup);
            error("dive");end;
        if not wy then 
            return false;end;
        State.nextActionAt=math.max(State.nextActionAt,os.clock()+Modules.Dive.Constants.RepeatDelaySeconds);
        State.nextPlanAt=0;
        State.allowPositioning=false;
        State.pending=nil;
        return true;
    end;
    local function launchAssistedDive85(wy,gy)
        if wy.legit then 
            return keeperHelper84(wy,gy);end;
        local E=keeperHelper19(wy.character,wy.humanoid);
        local Sy=(if E then gy.kind~="DIVE"else not E)or gy.delay~=0 or State.jump and not (context.Settings).KeeperJumpThenDive;
        if Sy or os.clock()-wy.readClock>0.09 or State.jump and(State.jump.phase~="AIRBORNE"or os.clock()-State.jump.launched<Constants.JumpDiveMinimumAge)then 
            State.nextPlanAt=0;noteSave('assisted dive plan expired');return false;elseif keeperHelper20(wy.character,wy.root)then 
            return false;elseif os.clock()<State.nextActionAt then 
            return false;
        end;
        keeperHelper9(true);
        local jy=readFlightFrame37(wy.character,wy.root,wy.humanoid);
        if not flightSaveAllowed(jy,(context.Settings).KeeperReactToMisses)or not keeperModeAllows(context.Settings,jy,'flight')then
            State.nextPlanAt=0;noteSave('goal threat disappeared before assisted dive',jy);return false;
        end;
        if jy and not keeperHelper32(wy.sourceTrajectory,jy.sourceTrajectory)then 
            State.lastFrame=nil;
            State.nextPlanAt=0;
            return false;end;
        if not jy or not jy.eta then 
            return false;elseif jy.flightKey~=wy.flightKey then 
            return false;elseif jy.context.goal~=wy.context.goal then 
            return false;elseif jy.context.team~=wy.context.team then 
            return false;
        end;
        if not(table.find(keeperHelper51(jy),gy.name))then 
            return false;end;
        local xy=selectDiveDirection52(jy,"DIVE",0,gy.name);
        if gy.useAssist then 
            xy.assist=keeperHelper54(jy,xy);elseif gy.try then 
            xy.assist=keeperHelper54(jy,xy);
        end;
        Sy=math.min(Modules.Dive.Constants.SaveWindowSeconds,jy.eta-saveReserve(jy));
        if Sy<=1.0E-4 then 
            return false;end;
        E=keeperHelper44(jy,Sy);
        Sy=keeperHelper48(jy,xy,E,true);
        if Sy then 
        else 
            if xy.assist then 
                xy.assist=nil;
                Sy=keeperHelper48(jy,xy,E,true);
            else end;end;
        if not Sy then
            noteSave('assisted Dive has no confirmed contact',jy,xy);return false;
        end;
        xy.contact=Sy;
        if not keeperHelper64(jy,xy,E)then
            noteSave('assisted Dive contact is blocked or too late',jy,xy);return false;
        end;
        -- Extra search is not permission to skip safe commit timing.
        wy=keeperHelper68(jy,xy,E);
        if wy.delay>0 then 
            State.lastFrame=jy;
            keeperHelper35(jy,wy);
            State.nextPlanAt=keeperHelper34(jy);
            State.allowPositioning=true;
            return false;end;
        if not commitWindowOpen(jy,os.clock())then 
            State.nextPlanAt=0;
            return false;end;
        E,gy={jy.character},Modules.Renderer.GetBall();
        if gy then 
            table.insert(E,gy);end;
        Q.FilterDescendantsInstances=E;
        Q.CollisionGroup=jy.root.CollisionGroup;
        wy=keeperHelper42(jy,xy,Sy.closest).Position-jy.root.Position;
        if wy.Magnitude>0.05 and (context.World):Raycast(jy.root.Position,wy,Q)then 
            return false;elseif keeperHelper19(jy.character,jy.humanoid)then 
            if State.motionLease then 
                return false;elseif State.jump then 
                if not((context.Settings).KeeperJumpThenDive)then 
                    return false;end;
            end;
        else 
            return false;
        end;
        State.leaseId=State.leaseId+1;
        local c={};
        c.character=jy.character;
        c.root=jy.root;
        c.lockName="GoalkeeperSave."..State.leaseId;
        c.lockHeld=false;
        c.closed=false;
        c.deadline=os.clock()+Modules.Dive.Constants.DurationSeconds+2;
        c.diveAt=os.clock();c.ballId=jy.ballId;
        State.motionLease=c;
        State.nextActionAt=os.clock()+Modules.Dive.Constants.RepeatDelaySeconds;
        local E,K;
        local Ty=false;
        local relockStopped=false;
        local function relockActive(state)
            if relockStopped then return false end;
            -- A catch event may arrive and be followed by a throw between motion updates.
            -- The recorded catch permanently ends this flight correction.
            local valid=not c.closed and not c.caughtAt and not c.possessionObserved and State.motionLease==c and c.root.Parent
                and (context.Player).Character==c.character
                and Modules.Match.IsGoalkeeperCharacter(c.character)
                and Modules.Renderer.GetMatchBallId()==c.ballId
                and Modules.Renderer.GetOwnedUserId()==nil
                and not(state and state.VolleyUserId);
            if valid then
                local goal=keeperHelper21(c.root);
                -- Unavailable geometry is not proof of a field/role change.
                -- Pause this update without retiring the current native Dive.
                if not goal then noteSave('dive correction waiting for goal context');return false end;
                valid=goal.goal==jy.context.goal and goal.team==jy.context.team;
            end;
            if not valid then
                relockStopped=true;
                State.trajectoryRelockStops=(State.trajectoryRelockStops or 0)+1;
                noteSave('dive correction stopped: possession or ball context changed');
            end;
            return valid;
        end;
        local ly,wy=pcall(makeTrajectoryRelock,{Read=Modules.Renderer.GetAuthoritativeMovementState,Root=jy.root,
 Active=relockActive,Create=Modules.Assist.CreateDiveRelock,Predict=Modules.Physics.GetStateAtTime,
 Accept=function(state,world,now)
  local team=jy.context.team;
  if team and state.BlockedGoalTeamName==team and type(Modules.Match.AreOwnGoalsEnabled)=="function"
   and not Modules.Match.AreOwnGoalsEnabled()then return false end;
  if keeperHelper36(state)then return false end;
  local isPass=state.LastKickKind==Modules.Actions.KickKinds.Pass
   or state.LastPassType~=nil and state.LastPassType~=Modules.Actions.PassTypes.Shot;
  local ok,position,at=pcall(function()
   local current=Modules.Physics.GetStateAtTime(table.clone(state),now,world,{});
   return Modules.Prediction.GetGoalCrossing(current,world,jy.context.goal,now,Modules.Prediction.Constants.GoalCrossingMaximumPredictionSeconds);
  end);
  -- Let the protected relock retry this same packet after a native error.
  -- A failed calculation must not be cached as a harmless flight.
  if not ok then error(position)end;
  local threat=keeperHelper3(position)and keeperHelper2(at)and at>now;
  if threat and isPass then
   local ready,clear=pcall(function()
    local current=Modules.Physics.GetStateAtTime(table.clone(state),now,world,{});
    local future=Modules.Physics.GetStateUntilBoundaryHits(current,at,world,1);
    return future and (not future.BoundaryHits or #future.BoundaryHits==0);
   end);
   if not ready then error(clear)end;
   threat=clear;
  end;
  if not threat then noteSave('deflection no longer threatens goal: no extra correction')end;
  return threat;
 end,
 Error=function(message)
  State.trajectoryRelockErrors=(State.trajectoryRelockErrors or 0)+1;
  State.lastTrajectoryRelockError=tostring(message):sub(1,240);
  noteSave('trajectory correction retry: native motion retained');
 end,
 Changed=function()State.trajectoryRelocks=(State.trajectoryRelocks or 0)+1;noteSave('authoritative trajectory changed during dive')end});
        local function my()
            if ly then 
                if c.controller then 
                    wy(c.controller,Modules.Clock.GetSmoothedServerTime());end;end;
        end;
        local function ly()
            return xy.basis;
        end;
        local function wy(qy,qy)
            if State.motionLease==c then 
                if c.controller then 
                    if c.controller==qy then 
                        finishMotionLease15(false,c);end;
                else 
                    finishMotionLease15(false,c);end;end;
        end;
        if setstackhidden then 
            setstackhidden(ly,true);
            setstackhidden(wy,true);
            setstackhidden(my,true);end;
        Sy=pcall(function()
            c.lockHeld=true;
            Modules.Movement.LockMovement(c.lockName);
            local qy,Wy=Modules.Dive.Constants.DurationSeconds,Modules.Dive.Constants.ServerRagdollBufferSeconds;
            pcall(Modules.Locks.Set,(context.Player),Modules.Locks.LockNames.GoalkeeperDive,jy.at+qy);
            pcall(Modules.Movement.SuppressServerRagdoll,c.lockName,qy+Wy,jy.at+qy+Wy);
            E=Modules.Dive.Run(jy.root,jy.humanoid,xy.choice,ly,{Assist=xy.assist,StartedAt=jy.at,OnCurveUpdated=my,Finish=wy});
            assert(E and State.motionLease==c and not c.closed);
            Wy=E;
            c.controller,State.controller=Wy,Wy;
            assert(keeperHelper19(jy.character,jy.humanoid));
            qy=assert(Modules.Dive.GetMotionSample(jy.root));
            Wy=Modules.Dive.GetDirectionChoice(qy.Direction,jy.cameraCF,jy.look).Name;
            local ly=Modules.Actions.GoalkeeperDive({AimDirection=xy.direction,DirectionName=Wy,DiveMotion=qy,ShotTime=jy.at});
            K={command=ly,ballId=jy.ballId,lease=c};
            State.pending=K;
            local wy,xy=pcall(Modules.Protocol.Send,ly);
            if wy then 
                if keeperHelper2(xy)then 
                    if ly.ActionId~=xy then 
                        Ty=true;
                        error("send");end;
                else 
                    Ty=true;
                    error("send");end;
            else 
                Ty=true;
                error("send");end;
            K.id=xy;
            if State.motionLease==c then 
                if not(c.closed)then 
                    pcall(Modules.Presentation.Play,jy.character,Wy,jy.at);end;end;
        end);
        State.nextActionAt=math.max(State.nextActionAt,os.clock()+(Sy and Modules.Dive.Constants.RepeatDelaySeconds or 0.4));
        if not Sy then 
            gy=c.controller~=nil;
            finishMotionLease15(true,c);
            if E and not gy then 
                pcall(E.Cancel);end;
            if State.pending==K then 
                State.pending=nil;end;
            if Ty then 
                State.failed=true;
                releaseQueuedJump81(true);end;
            return false;end;
        noteSave('dive command sent',jy,xy);
        keeperHelper12(c.diveAt);
        keeperHelper17();
        State.jump=nil;
        return true;
    end;
    local trajectoryWalkTarget=(function()
-- Native flight sampling for walking only. Never starts Jump/Dive or changes
-- the ball. KaliHub's coverage, movement ownership and manual override remain.
return function(c)
 return function(frame,depth,allowFree)
  if frame.isCoverage or not frame.state or not frame.state.Position or not frame.world then return nil end
  local now=c.Clock();local elapsed=math.max(0,now-frame.readClock)
  local remaining=frame.eta and frame.eta-elapsed
  local incoming=frame.goalPosition~=nil and not frame.miss and remaining and remaining>0 and remaining<math.huge
  if not incoming and not allowFree then return nil end
  local cached=frame.walkTrajectory
  if cached and cached.depth==depth and cached.allowFree==allowFree and now-cached.at<.05 then return cached.point end
  local goal=frame.context
  local function at(t)
   local ok,state=pcall(c.Predict,table.clone(frame.state),frame.at+elapsed+t,frame.world,{})
   if not ok or not state or typeof(state.Position)~='Vector3'then return nil end
   return state.Position
  end
  local current=at(0)
  if not current then return nil end
  local distance=(current-goal.goal.Position):Dot(goal.forward)
  if distance<0 then return nil end
  local requestedDepth=depth
  local point=current
  if incoming then
   if distance>depth then
    local horizon=math.min(remaining,1.6);local left=0
    local found=false
    for i=1,8 do
     local right=horizon*i/8;local sample=at(right)
     if not sample then return nil end
     if(sample-goal.goal.Position):Dot(goal.forward)<=depth then
      for _=1,5 do
       local middle=(left+right)*.5;local refined=at(middle)
       if not refined then return nil end
       if(refined-goal.goal.Position):Dot(goal.forward)>depth then left=middle
       else right=middle;sample=refined end
      end
      point=sample;found=true;break
     end
     left=right
    end
    if not found then point=at(math.min(remaining,.15));if not point then return nil end end
   else depth=math.max(0,math.min(depth,distance));point=frame.goalPosition end
  else
   point=at(.15);if not point then return nil end
   local d=(point-goal.goal.Position):Dot(goal.forward)
   if d<0 then return nil end
   -- Shadow the free ball from inside the defended goal corridor; do not chase
   -- a pass sideways across the penalty area or run after a departing ball.
   local lateral=(point-goal.goal.Position):Dot(goal.right)
   point=goal.goal.Position+goal.right*(lateral*depth/math.max(depth,d))
  end
  local half=math.max(.5,c.HalfWidth(goal)-math.max(2,frame.radius or 0))
  local target=goal.goal.Position+goal.forward*depth
   +goal.right*math.clamp((point-goal.goal.Position):Dot(goal.right),-half,half)
  frame.walkTrajectory={at=now,depth=requestedDepth,allowFree=allowFree,point=target}
  return target
 end
end

end)()({Clock=os.clock,Predict=function(...)return Modules.Physics.GetStateAtTime(...)end,HalfWidth=keeperHelper22})
    local limitWalkCommand=(function()
-- Bound the actual post-smoothing command, not the desired target, so a long
-- frame or high movement speed cannot step through the stopping radius.
return function(move,delta,stop,speed,dt)
 if typeof(move)~='Vector3'or typeof(delta)~='Vector3' then return Vector3.zero end
 if type(dt)~='number'or dt~=dt or dt<=0 or dt>.25 then return Vector3.zero end
 if type(speed)~='number'or speed~=speed or speed<=0 or speed==math.huge then return Vector3.zero end
 local distance=delta.Magnitude
 if distance<=stop or move.Magnitude<=.00001 or move:Dot(delta)<=0 then return Vector3.zero end
 local limit=math.clamp((distance-stop)/(speed*dt),0,1)
 return move.Unit*math.min(move.Magnitude,limit)
end

end)()
    local function neutralKeeperTarget(goal,forward,right,target,halfWidth)
        local offset=target-goal
        local side=offset:Dot(right)
        local limit=math.min(3,math.max(0,halfWidth*.22))
        -- Compress lateral tracking into a small corridor around the centre.
        -- Keep the native depth chosen for this goal and ball situation.
        return goal+forward*offset:Dot(forward)+right*math.clamp(side*.35,-limit,limit)
    end
    local function quickPositionCommand(delta,stop,speed,dt)
        local distance=delta.Magnitude
        if distance<=stop or speed<=0 or dt<=0 or dt>.25 then return Vector3.zero end
        -- Use normal running input until the final short stopping approach.
        -- The per-frame movement bound below prevents crossing the stop radius.
        local approach=math.max(.3,speed*.05)
        return delta.Unit*math.min(1,(distance-stop)/approach)
    end
    local function keeperHelper86(V,U)
        if State.allowPositioning then 
            if not((context.Settings).KeeperAutoPosition)then 
                keeperHelper9(true);
                return;end;
        else 
            keeperHelper9(true);
            return;end;
        if State.jump then 
            keeperHelper9(false);
            return;elseif State.controller then 
            keeperHelper9(false);
            return;
        end;
        if (context.Settings).KeeperManualFirst then 
            if hasManualMovement5()then 
                State.manualUntil=os.clock()+Constants.ManualReleaseGrace;
                keeperHelper9(false);
                return;end;end;
        if os.clock()<State.manualUntil or os.clock()-V.readClock>=Constants.CachedFrameMaxAge then 
            keeperHelper9(true);
            return;end;
        if keeperHelper20(V.character,V.root)or not Modules.Controllers.IsLanded(V.character,V.humanoid)then 
            keeperHelper9(false);
            return;end;
        local E=V.eta and V.eta-math.max(0,os.clock()-V.readClock)or nil;
        local K,Ty,ly=E~=nil and E>0 and V.goalPosition~=nil,V.isCoverage==true,(context.Settings).KeeperStyle=="Legit";
        local tracking=(context.Settings).KeeperTrackBall==true;
        local trackingFree=tracking and (context.Settings).KeeperFollowFreeBall==true and not Ty
            and V.state and keeperHelper3(V.state.Position)and V.world~=nil;
        local wy=ly and"Legit"or (context.Settings).KeeperPositionMode;
        if ly then 
            if K then 
                if (V.pass or V.flick)and not tracking then 
                    keeperHelper9(true);
                    return;elseif not tracking and not(V.legitCommit and V.legitCommit>0)then 
                    keeperHelper9(true);
                    return;
                end;end;
        else 
            local xy=Ty and(State.coverageFailed or not((context.Settings).KeeperPreShotCoverage or V.rushOut));
            if xy or not trackingFree and(if Ty then not Ty else not K)and wy=="Incoming Shots"then 
                keeperHelper9(true);
                return;elseif V.eta and not trackingFree then 
                if not(K)then 
                    if not(V.loose)then 
                        keeperHelper9(true);
                        return;end;end;
            end;end;
        local xy=V.context;
        local my,qy,gy=xy.goal.Position,Constants.HomeDepth;
        if ly then 
            local Sy=0;
            if K then 
                if V.miss then 
                else 
                    local jy,Wy,ty=math.max(0.5,keeperHelper22(xy)-2),V.state.Position-my,V.goalPosition-my;
                    local cy,Cy=Wy:Dot(xy.forward),ty:Dot(xy.forward);
                    local Fy=cy-Cy>0.001 and math.clamp((cy-qy)/(cy-Cy),0,1)or 1;
                    Sy=math.clamp(Wy:Lerp(ty,Fy):Dot(xy.right),-jy,jy);end;
            else end;
            gy=my+xy.forward*qy+xy.right*Sy;
        else 
            local Sy,jy=V.state.Position-my,math.max(0.5,keeperHelper22(xy)-2);
            local Wy=Sy:Dot(xy.right)*qy/math.max(qy,Sy:Dot(xy.forward));
            if K then 
                Sy=(V.goalPosition-my):Dot(xy.right);
                Wy=math.clamp((V.root.Position-my):Dot(xy.right),Sy-Constants.SafeLateralReach,Sy+Constants.SafeLateralReach);
                qy=if V.state.Position.Y-V.root.Position.Y>5 then math.max(3.5,qy-2.5)else qy;
            else end;
            Wy=math.clamp(Wy,-jy,jy);
            gy=Ty and V.coverageTarget or my+xy.forward*qy+xy.right*Wy;end;
        local trackedTarget=tracking and trajectoryWalkTarget(V,qy,trackingFree);
        if trackedTarget then gy=trackedTarget end;
        if trackingFree and not trackedTarget and not K then keeperHelper9(true);return end;
        gy=neutralKeeperTarget(xy.goal.Position,xy.forward,xy.right,gy,keeperHelper22(xy));
        if State.positionGoal~=xy.goal or State.positionCoverage~=Ty or State.positionFlight~=V.flightKey or State.positionMode~=wy or State.positionTracking~=tracking then 
            keeperHelper8();
            State.positionGoal=xy.goal;
            State.positionCoverage=Ty;
            State.positionFlight=V.flightKey;
            State.positionMode=wy;State.positionTracking=tracking;
            State.positionTarget=gy;elseif keeperHelper1(gy-State.positionTarget).Magnitude>Constants.TargetChangeDeadzone then 
            my=K and E<0.35 and 1 or 1-math.exp(-math.clamp(U,0,0.1)/.05);
            State.positionTarget=State.positionTarget:Lerp(gy,my);
        end;
        local positionOffset=State.positionTarget-xy.goal.Position;
        local positionLimit=math.min(3,math.max(0,keeperHelper22(xy)*.22));
        State.positionTarget=xy.goal.Position+xy.forward*positionOffset:Dot(xy.forward)
            +xy.right*math.clamp(positionOffset:Dot(xy.right),-positionLimit,positionLimit);
        my,qy,wy=keeperHelper1(State.positionTarget-V.root.Position),.5,.22;
        qy=math.max(qy,wy+0.05);
        ly=my.Magnitude;
        if State.positionActive then 
            if ly<=(Ty and wy+math.min(0.15,(qy-wy)*0.5)or wy)then 
                keeperHelper9(true);
                return;end;elseif ly<qy then 
            if State.ownedMove then 
                keeperHelper9(true);end;
            return;
        else 
            State.positionActive=true;
        end;
        local walkSpeed=math.max(V.humanoid.WalkSpeed,keeperHelper1(Modules.Controllers.GetLocomotionVelocity(V.character,V.humanoid)).Magnitude);
        my=quickPositionCommand(my,wy,walkSpeed,U);
        my=limitWalkCommand(my,keeperHelper1(State.positionTarget-V.root.Position),wy,walkSpeed,U);
        if my.Magnitude<0.005 then
            keeperHelper9(true);
            return;end;
        if Ty or trackedTarget then 
            if State.walkFiltered~=V.character then 
                State.walkFiltered=V.character;
                Y.FilterDescendantsInstances={V.character};end;
            Y.CollisionGroup=V.root.CollisionGroup;
            qy,E,gy=V.root.Position,my.Unit*math.min(ly,3),xy.right*math.max(0.5,V.root.Size.X*0.4);
            if (context.World):Raycast(qy,E,Y)or (context.World):Raycast(qy+gy,E,Y)or (context.World):Raycast(qy-gy,E,Y)then 
                keeperHelper9(true);
                State.allowPositioning=false;
                return;end;end;
        Modules.Controllers.SetMoveCommand(V.character,my);
        State.ownedMove,State.moveCharacter=my,V.character;
        (context.Automation).keeperWalking=my;
    end;
    local function keeperHelper87(Y)
        if type(Y)~="table"then 
            return;end;
        -- Ownership can change twice between native motion callbacks.
        -- Record the event on this exact ball/character lease, not a future Dive.
        local lease=State.motionLease;
        if Y.Kind=="Owned"and Y.OwnerUserId~=nil and lease and not lease.closed
            and Y.BallId==lease.ballId and lease.character==(context.Player).Character then
            lease.possessionObserved=true;
        end;
        if Y.Kind=="Movement"or Y.Kind=="Removed"then 
            if Y.BallId~=Modules.Renderer.GetMatchBallId()then 
                return;end;
            State.nextPlanAt=0;
            local V=Y.Kind=="Movement"and keeperHelper31(Y.State)or nil;
            if V and(V.movementSequence~=nil or V.actionId~=nil or V.flightStartedAt~=nil)then 
                if State.keeperWait then 
                    if not(keeperHelper32(State.keeperWait.trajectory,V))then 
                        State.keeperWait=nil;end;
                else 
                    State.keeperWait=nil;end;
            else 
                State.keeperWait=nil;end;
        else 
            local V=Y.Kind=="Owned"and Y.OwnerUserId==(context.Player).UserId and(Y.IsDiveCatch or Y.IsGoalkeeperJumpCatch);
            if V then 
                if State.pending then 
                    if Y.BallId==State.pending.ballId then
                        local lease=State.pending.lease
                        if lease and lease.character==(context.Player).Character then
                            if lease==State.motionLease and not lease.closed then
                                ownedRecovery.Caught(lease,os.clock())
                            elseif State.recovery and State.recovery.lockName==lease.lockName then
                                ownedRecovery.Caught(State.recovery,os.clock())
                            end
                        end
                        State.pending=nil;end;end;end;end;
    end;
    local function keeperHelper88(V)
        local U=State.pending;
        if U then 
            if type(V)~="table"then 
                return;elseif type(V.Command)~="table"then 
                return;elseif V.Protocol~="ActionCommand"then 
                return;elseif V.Phase~="ExecuteRejected"then 
                return;elseif V.Command.ActionId~=(U.id or U.command.ActionId)then 
                return;
            end;
        else 
            return;end;
        U=math.max(0.25,tonumber(V.CooldownRemainingSeconds)or 0.25);
        U=if keeperHelper2(V.CooldownEndsAt)then math.max(U,V.CooldownEndsAt-(context.World):GetServerTimeNow())else U;
        State.nextActionAt=math.max(State.nextActionAt,os.clock()+U);noteSave('server rejected dive');
        V=State.controller~=nil;
        finishMotionLease15(true);
        if V then 
            if (context.Player).Character then 
                Modules.Presentation.Stop((context.Player).Character);end;end;
        State.pending=nil;
    end;
    local function readCarrierFrame89(U,E,K,n)
        if (context.Settings).KeeperCloseRush then 
            if State.rushFailed then
                if os.clock()<(State.rushRetryAt or 0)then noteSave('carrier rejected: retry after previous native failure');return nil end
                State.rushFailed=nil
            end
            if keeperHelper2(n.owner)then 
                if n.owner==(context.Player).UserId then 
                    noteSave('carrier rejected: local player owns ball');return nil;elseif os.clock()<State.nextActionAt then 
                    noteSave('carrier rejected: native repeat cooldown');return nil;
                end;
            else 
                noteSave('carrier rejected: no identified owner');return nil;
            end;
        else 
            noteSave('carrier rejected: close rush disabled');return nil;end;
        local carrierId,carrierBallId=n.owner,n.ballId;
        local I=Modules.Actors.GetByUserId(n.owner);
        n=I and Modules.Actors.GetCharacter(I);
        local Ty=n and(n:FindFirstChildOfClass("Humanoid"));
        local ly=Ty and Modules.Motion.GetPosition(n);
        local wy=ly and Modules.Motion.GetVelocity(n);
        if keeperHelper3(ly)then 
            if not(keeperHelper3(wy))then 
                noteSave('carrier rejected: invalid carrier velocity');return nil;end;
        else 
            noteSave('carrier rejected: carrier position unavailable');return nil;end;
        local xy=Modules.Motion.GetDisplayDelaySeconds(n)*(context.Settings).AutoTackleLead/100;
        local my=ly+keeperHelper1(wy)*(keeperHelper2(xy)and xy or 0);
        if math.min(keeperHelper1(ly-E.Position).Magnitude,keeperHelper1(my-E.Position).Magnitude)>Constants.RushRange then 
            noteSave('carrier rejected: owner outside configured rush radius');return nil;end;
        if Ty.Health<=0 then 
            noteSave('carrier rejected: carrier is dead');return nil;elseif State.jump then 
            noteSave('carrier rejected: keeper jump active');return nil;elseif State.motionLease then 
            noteSave('carrier rejected: keeper dive active');return nil;elseif keeperHelper19(U,K)then 
            if keeperHelper7()then 
                noteSave('carrier rejected: manual input override');return nil;elseif Modules.Role.IsGoalkeeper()then 
                if Modules.Controllers.IsLanded(U,K)then 
                    if keeperHelper23(I,n)then 
                        if Modules.Dribble.IsDribbling(n)then 
                            noteSave('carrier rejected: carrier protected by dribble');return nil;end;
                    else 
                        noteSave('carrier rejected: carrier excluded by team policy');return nil;end;
                else 
                    noteSave('carrier rejected: keeper not landed');return nil;end;
            else 
                noteSave('carrier rejected: native goalkeeper role unavailable');return nil;
            end;
        else 
            noteSave('carrier rejected: keeper inactive or role changed');return nil;
        end;
        I,xy=Modules.Carry.GetOwnedPosition(n),keeperHelper21(E);
        if keeperHelper3(I)then 
            if(I-ly).Magnitude>7 then 
                noteSave('carrier rejected: owned ball too far from owner');return nil;elseif xy then 
                if(my-xy.goal.Position):Dot(xy.forward)<0 then 
                    noteSave('carrier rejected: carrier behind defended goal');return nil;end;
            else 
                noteSave('carrier rejected: defended goal unavailable');return nil;
            end;
        else 
            noteSave('carrier rejected: owned ball position unavailable');return nil;end;
        I=Modules.Grounding.GetStandingY(K,E);
        if not(keeperHelper2(I))then 
            noteSave('carrier rejected: keeper standing height unavailable');return nil;end;
        local observedCarrier=ly;
        ly=(context.World).CurrentCamera;
        local v={character=U,root=E,humanoid=K,rootCF=E.CFrame,floorY=I,context=xy,target=n,carrierId=carrierId,carrierBallId=carrierBallId,carrierObservedPosition=observedCarrier,targetPosition=my,targetVelocity=keeperHelper1(wy),targetRise=wy.Y,targetAirborne=not Modules.Controllers.IsLanded(n,Ty),gravity=(context.World).Gravity,cameraCF=ly and ly.CFrame or E.CFrame,halfWidth=keeperHelper22(xy),zone=keeperHelper24(xy)};
        return v;
    end;
    local function keeperHelper90(U,R)
        local E,K=U:Dot(R.forward),U:Dot(R.right);
        if E<-0.2 then 
            return false;end;
        R=(context.Settings).KeeperDiveFilter;
        if R=="Forward"then 
            return E>0.9;end;
        if R=="Left"then 
            return K<-0.35;end;
        if R=="Right"then 
            return K>0.35;end;
        if R=="Left + Right"then 
            return math.abs(K)>0.35;end;
        return true;
    end;
    local function keeperHelper91()
        if not(State.tackleBox)then 
            local R,E,K=math.huge,-math.huge,math.huge;
            for n,n in Modules.Combat.Parts,nil,nil do 
                R,E=math.min(R,n.CFrameOffset.Y-n.Size.Y*0.5),math.max(E,n.CFrameOffset.Y+n.Size.Y*0.5);
                K=math.min(K,n.Size.X,n.Size.Z);end;
            local n=Modules.Hitboxes.SlideTackle;
            assert(keeperHelper2(E-R)and keeperHelper2(K)and keeperHelper3(n.Size));
            State.tackleBox={Size=n.Size+Vector3.new(K,E-R,K),CFrameOffset=n.CFrameOffset};
            State.tackleBodyHeight=(E+R)*0.5;end;
        return State.tackleBox,State.tackleBodyHeight;
    end;
    local function keeperHelper92(E,K)
        local box,bodyHeight=keeperHelper91();
        local goal,zone=E.context,E.zone;
        local limit=math.min(Constants.RushContactLimit,Modules.Dive.Constants.HitboxCurveSeconds);
        local function targetAt(t)
            local p=E.targetPosition+E.targetVelocity*t;
            local y=E.targetAirborne and math.max(E.targetPosition.Y+E.targetRise*t-.5*E.gravity*t*t,E.rootCF.Position.Y)or E.targetPosition.Y;
            return Vector3.new(p.X,y+bodyHeight,p.Z);
        end;
        local previousRoot=keeperHelper42(E,K,0).Position;
        local previousTarget=targetAt(0);
        if(previousRoot-goal.goal.Position):Dot(goal.forward)<-.5 or zone and not keeperHelper25(zone,previousRoot)then return nil end;
        if Modules.Hitboxes.ContainsPointAtCFrame(CFrame.lookAt(previousRoot,previousRoot+K.direction)*box.CFrameOffset,box,previousTarget)then return 0,previousTarget end;
        local t=0;
        while t<limit-1e-6 do
            local before=t;t=math.min(limit,t+Constants.RushStep);
            local root=keeperHelper42(E,K,t).Position;
            if(root-goal.goal.Position):Dot(goal.forward)<-.5 or zone and not keeperHelper25(zone,root)then return nil end;
            local target=targetAt(t);
            local pose=CFrame.lookAt(root,root+K.direction);
            s.CFrame=pose;
            local alpha=Modules.Hitboxes.GetSegmentEnterAlpha(s,box,previousTarget+root-previousRoot,target);
            if keeperHelper2(alpha)and alpha>=0 and alpha<=1 then
                return before+(t-before)*alpha,previousTarget:Lerp(target,alpha);
            end;
            previousRoot,previousTarget=root,target;
        end;
        return nil;
    end;
    local function keeperHelper93(E,K,n)
        local I=E.context;
        local Ty=K:Dot(I.forward);
        if Ty>=0 then 
            return true;end;
        local ly=n-I.goal.Position;
        n=ly:Dot(I.forward);
        if n<=0 then 
            return false;end;
        local wy=ly:Dot(I.right)+K:Dot(I.right)*n/-Ty;
        return math.abs(wy)>E.halfWidth+Modules.Physics.BallRadius;
    end;
    local function keeperHelper94(K,n,I)
        local Ty,ly={K.character,K.target},Modules.Renderer.GetBall();
        if ly then 
            table.insert(Ty,ly);end;
        Q.FilterDescendantsInstances=Ty;
        Q.CollisionGroup=K.root.CollisionGroup;
        local wy,xy,my=Vector3.new(-n.direction.Z,0,n.direction.X)*math.max(0.5,K.root.Size.X*0.4),0,K.root.Position;
        while xy<I-1.0E-6 do 
            xy=math.min(I,xy+0.05);
            ly=keeperHelper42(K,n,xy).Position;
            Ty=ly-my;
            if Ty.Magnitude>0.001 then 
                if (context.World):Raycast(my,Ty,Q)then 
                    return false;elseif (context.World):Raycast(my+wy,Ty,Q)then 
                    return false;elseif (context.World):Raycast(my-wy,Ty,Q)then 
                    return false;
                end;end;
            my=ly;end;
        return true;
    end;
    local function selectDiveDirection95(K)
        local n,I=keeperHelper4(K.targetPosition-K.root.Position,K.context.forward),keeperHelper4(K.rootCF.LookVector);
        if (context.Settings).KeeperCarrierSilentAim~=false and (context.Settings).KeeperStyle~="Legit"then
            local function aimAt(direction)
                for attempt=1,3 do
                    if not keeperHelper90(direction,K.context)then return nil end;
                    local choice,name,best=nil,nil,-math.huge;
                    for _,label in j do
                        local candidate=Modules.Dive.GetDirectionChoiceByName(label);
                        local score=Modules.Dive.GetWorldDirection(candidate,K.cameraCF,I):Dot(direction);
                        if score>best then choice,name,best=candidate,label,score end;
                    end;
                    if not choice then return nil end;
                    local right=Vector3.new(-direction.Z,0,direction.X);
                    local forward=keeperHelper4(direction*choice.Forward-right*choice.Right,I);
                    local basis=CFrame.lookAt(K.cameraCF.Position,K.cameraCF.Position+forward);
                    local plan={kind="DIVE",name=name,choice=choice,direction=direction,origin=K.rootCF,delay=0,basis=basis};
                    local contact,point=keeperHelper92(K,plan);
                    if not contact or not keeperHelper93(K,direction,point)or not keeperHelper94(K,plan,contact)then return nil end;
                    local nextDirection=keeperHelper4(K.targetPosition+K.targetVelocity*contact-K.root.Position,direction);
                    if nextDirection:Dot(direction)>.999999 then plan.score=contact;return plan end;
                    direction=nextDirection;
                end;
                -- A broad-phase edge contact alone is not a converged aim.
                return nil;
            end;
            local aimed=aimAt(n);
            if aimed then return aimed end;
            local box,bodyHeight=keeperHelper91();
            local offset=K.targetPosition-K.root.Position;
            offset=Vector3.new(offset.X,0,offset.Z);
            local distance=Modules.Dive.GetDistance(K.character);
            local limit=math.min(Constants.RushContactLimit,Modules.Dive.Constants.HitboxCurveSeconds);
            local front=box.Size.Z*.5-box.CFrameOffset.Position.Z;
            local function gap(t)
                local radial=(offset+K.targetVelocity*t).Magnitude-Modules.Dive.GetTravel(t,distance);
                local native=Modules.Dive.Constants;
                local rootY=K.rootCF.Position.Y+math.max(K.floorY-K.rootCF.Position.Y,native.InitialVerticalVelocity*t+.5*native.GravityStudsPerSecondSquared*t*t);
                local targetY=K.targetAirborne and math.max(K.targetPosition.Y+K.targetRise*t-.5*K.gravity*t*t,K.rootCF.Position.Y)or K.targetPosition.Y;
                local vertical=math.abs(targetY+bodyHeight-rootY-box.CFrameOffset.Position.Y)-box.Size.Y*.5;
                return math.max(radial-front,front-box.Size.Z-radial,vertical);
            end;
            -- Native travel/body height supply a time seed, never a verdict.
            -- Use the same bounded time window/step as the native contact test.
            local before,t=0,0;
            if gap(0)>0 then
                while t<limit-1e-6 do
                    before=t;t=math.min(limit,t+Constants.RushStep);
                    if gap(t)<=0 then
                        for _=1,8 do
                            local middle=(before+t)*.5;
                            if gap(middle)>0 then before=middle else t=middle end;
                        end;
                        local direction=keeperHelper4(K.targetPosition+K.targetVelocity*t-K.root.Position,n);
                        return aimAt(direction);
                    end;
                end;
            end;
            -- Exact mode never commits a sideways discrete fallback.
            return nil;
        end;
        local iy;
        for Ty,ly in j,nil,nil do 
            Ty=Modules.Dive.GetDirectionChoiceByName(ly);
            local j=Modules.Dive.GetWorldDirection(Ty,K.cameraCF,I);
            if keeperHelper90(j,K.context)then 
                if j:Dot(n)>0 then 
                    local v={kind="DIVE",name=ly,choice=Ty,direction=j,origin=K.rootCF,delay=0};
                    local I,Ty=keeperHelper92(K,v);
                    if I then 
                        if keeperHelper93(K,j,Ty)then 
                            v.score=I+0.08*(1-j:Dot(n));
                            iy=if iy then if v.score<iy.score then if keeperHelper94(K,v,I)then v else iy else iy else if keeperHelper94(K,v,I)then v else iy;
                        else end;
                    else end;
                else end;
            else end;end;
        return iy;
    end;
    local commitCarrierDive=(function()
-- Keep Role.Dive's cooldown, ownership and native command lifecycle. Scope the
-- motion override to this one verified carrier contact and restore all hooks.
return function(c)
 return function(character,plan,frame)
  if not c.Current(frame)then return true,false end
  local dive=c.Dive
  local run,choice,world=dive.Run,dive.GetDirectionChoice,dive.GetWorldDirection
  local called=false
  local camera=plan.basis or frame.cameraCF
  local choose=function(move,view,look,...)
   if typeof(move)=='Vector3'and move.Magnitude>.001 and move.Unit:Dot(plan.direction)>.9999 then return plan.choice end
   return choice(move,view,look,...)
  end
  local direction=function(selected,view,look,...)
   if selected==plan.choice then return plan.direction end
   return world(selected,view,look,...)
  end
  local replacement=function(root,humanoid,selected,basis,options)
   if root~=frame.root or humanoid~=frame.humanoid or called then return run(root,humanoid,selected,basis,options)end
   called=true
   if not c.Current(frame)then return nil end
   local expected=world(selected,camera,frame.rootCF.LookVector)
   if typeof(expected)~='Vector3'or expected:Dot(plan.direction)<.9999 then return nil end
   local cfg=table.clone(options or{})
   -- The carrier solver validated unassisted motion. A previous loose-flight
   -- assist or relock would invalidate that contact and can steer backwards.
   cfg.Assist=nil;cfg.OnCurveUpdated=nil
   return run(root,humanoid,selected,function()return camera end,cfg)
  end
  dive.Run=replacement;dive.GetDirectionChoice=choose;dive.GetWorldDirection=direction
  local ok,nativeOK,accepted=pcall(c.NativeCall,character,plan,camera,frame.rootCF.LookVector)
  if dive.Run==replacement then dive.Run=run end
  if dive.GetDirectionChoice==choose then dive.GetDirectionChoice=choice end
  if dive.GetWorldDirection==direction then dive.GetWorldDirection=world end
  if not ok then return false,false end
  return nativeOK,accepted==true and called
 end
end

end)()({Dive=setmetatable({},{__index=function(_,k)return Modules.Dive[k]end,__newindex=function(_,k,v)Modules.Dive[k]=v end}),
 NativeCall=keeperHelper83,
 Current=function(frame)
  if context.Player.Character~=frame.character or not frame.character.Parent
   or frame.character:FindFirstChild('HumanoidRootPart')~=frame.root
   or frame.character:FindFirstChildOfClass('Humanoid')~=frame.humanoid
   or frame.humanoid.Health<=0 then return false end
  local actor=Modules.Actors.GetByUserId(frame.carrierId)
  local target=actor and Modules.Actors.GetCharacter(actor)
  local humanoid=target and target:FindFirstChildOfClass('Humanoid')
  return Modules.Renderer.GetOwnedUserId()==frame.carrierId and Modules.Renderer.GetMatchBallId()==frame.carrierBallId
   and target~=nil and target==frame.target and target.Parent~=nil and humanoid~=nil and humanoid.Health>0
   and not Modules.Dribble.IsDribbling(target)
 end})
    local function keeperHelper96(v,U,R,E)
        local K=readCarrierFrame89(v,U,R,E);
        
        if K and not keeperModeAllows(context.Settings,K,'carrier')then
            noteSave('carrier excluded by Dive mode');return false;
        end;
        E=K and(selectDiveDirection95(K));
        if K and not E then noteSave('carrier has no clear reachable contact')end;
        if not E then 
            return false;end;
        if Modules.Renderer.GetOwnedUserId()~=K.carrierId or Modules.Renderer.GetMatchBallId()~=K.carrierBallId then
            State.nextPlanAt=0;noteSave('carrier released ball before dive');return false;end;
        if Modules.Dribble.IsDribbling(K.target)then noteSave('carrier started dribble');return false;end;
        R=keeperHelper4(U.CFrame.LookVector);
        if State.ownedMove then 
            keeperHelper9(true);end;
        local Q,L=commitCarrierDive(v,E,K);
        if not(Q)then 
            State.rushFailed=true;State.rushRetryAt=os.clock()+1;
            pcall(Modules.Role.Cleanup);
            return false;end;
        if not(L)then 
            noteSave('native carrier dive rejected');return false;end;
        noteSave('native carrier dive accepted');
        State.nextActionAt=math.max(State.nextActionAt,os.clock()+Modules.Dive.Constants.RepeatDelaySeconds);
        State.nextPlanAt=0;
        State.allowPositioning=false;
        State.pending=nil;
        return true;
    end;
    local function keeperHelper97(L,v,V)
        local O=keeperHelper1(V)*Constants.CoverageLeadSeconds;
        V=v+(if O.Magnitude>Constants.CoverageMaximumLead then O.Unit*Constants.CoverageMaximumLead else O)-L.goal.Position;
        local O,U,R=V:Dot(L.right),V:Dot(L.forward),keeperHelper22(L);
        if U<=2 then 
            return nil;elseif U>Constants.CoverageRange then 
            return nil;
        end;
        v,V=math.min(math.clamp(U*0.3,Constants.CoverageMinimumDepth,math.max(Constants.CoverageMinimumDepth,Constants.HomeDepth)),U-1.25),Vector3.new(-R-O,0,-U).Unit+Vector3.new(R-O,0,-U).Unit;
        if math.abs(V.Z)<1.0E-4 then 
            return nil;end;
        local E=math.max(0.5,R-1.5);
        return L.goal.Position+L.forward*v+L.right*math.clamp(O+(v-U)*V.X/V.Z,-E,E);
    end;
    local function keeperHelper98(v,V,O,U)
        local R=keeperHelper24(v);
        if R then 
            if not(keeperHelper25(R,O))then 
                return nil;end;
        else 
            return nil;end;
        local u=keeperHelper1(O-v.goal.Position);
        O=u:Dot(v.forward);
        if O<=keeperHelper22(v,v.forward)+Constants.RushOutGap then 
            return nil;elseif O>Constants.RushOutDepth then 
            return nil;elseif keeperHelper1(U):Dot(v.forward)>Constants.RushOutRetreat then 
            return nil;
        end;
        for M,E in (context.Players):GetPlayers()do 
            M=E.Character;
            if E~=(context.Player)then 
                if M then 
                    if M~=V then 
                        if M.Parent then 
                            if keeperHelper23(E,M)then 
                                U=Modules.Motion.GetPosition(M);
                                if keeperHelper3(U)then 
                                    if keeperHelper25(R,U)then 
                                        if(U-v.goal.Position):Dot(v.forward)<O+Constants.RushOutLane then 
                                            return nil;end;end;end;end;end;end;end;end;end;
        local M,V,O,U=R.CFrame:PointToObjectSpace(v.goal.Position+u.Unit*(u.Magnitude-Constants.RushOutGap)),math.max(0,R.Size.X*0.5-Constants.RushOutZoneMargin),math.max(0,R.Size.Z*0.5-Constants.RushOutZoneMargin),R.CFrame;
        v=(table.pack)(Vector3.new(math.clamp(M.X,-V,V),M.Y,math.clamp(M.Z,-O,O)));
        return U:PointToWorldSpace(unpackPacked(v));
    end;
    local function keeperHelper99(v,V,O,U,R)
        local u=U.phase=="VOLLEY";
        local Z=u and U.state.VolleyUserId or U.owner;
        if U.phase~="OWNED"and not u then 
            return nil;elseif keeperHelper2(Z)then 
            if Z==(context.Player).UserId then 
                return nil;end;
        else 
            return nil;
        end;
        local H=Modules.Actors.GetByUserId(Z);
        local E=H and Modules.Actors.GetCharacter(H);
        local K=E and(E:FindFirstChildOfClass("Humanoid"));
        if K then 
            if K.Health<=0 then 
                return nil;elseif not(keeperHelper23(H,E))then 
                return nil;
            end;
        else 
            return nil;end;
        H=Modules.Motion.GetPosition(E);
        local p,n=u and H or Modules.Renderer.GetPosition(),Modules.Motion.GetVelocity(E);
        if keeperHelper3(p)then 
            if keeperHelper3(H)then 
                if keeperHelper3(n)then 
                    if(p-H).Magnitude>7 then 
                        return nil;end;
                else 
                    return nil;end;
            else 
                return nil;end;
        else 
            return nil;end;
        H=V.Position-R.goal.Position;
        local y=H:Dot(R.forward);
        if y<-1 then 
            return nil;elseif y>Constants.CoverageRange then 
            return nil;elseif math.abs(H:Dot(R.right))>keeperHelper22(R)+22 then 
            return nil;
        end;
        y=(context.Settings).KeeperRushOut and not u and keeperHelper98(R,E,p,n)or nil;
        H=y or((context.Settings).KeeperPreShotCoverage and keeperHelper97(R,p,n)or nil);
        if not H then 
            return nil;end;
        return{isCoverage=true,character=v,root=V,humanoid=O,context=R,target=E,targetHumanoid=K,owner=Z,ballId=U.ballId,phase=U.phase,coverageTarget=H,rushOut=y~=nil,state={Position=p},flightKey=u and U.flightKey or Z,readClock=os.clock(),goalFrame=R.goal.CFrame};
    end;
    local function updateCoverage100(H,y,L,v,V,O)
        if State.coverageFailed and os.clock()>=(State.coverageRetryAt or 0)then State.coverageFailed=nil end;
        local U=(context.Settings).KeeperPreShotCoverage or (context.Settings).KeeperRushOut;
        if(if U then State.coverageFailed else not U)or not (context.Settings).KeeperAutoPosition or State.jump or State.controller or not Modules.Controllers.IsLanded(H,L)then 
            State.coverageFrame=nil;
            State.allowPositioning=false;
            keeperHelper9(true);
            return false;end;
        if (context.Settings).KeeperManualFirst then 
            if hasManualMovement5()then 
                State.manualUntil=os.clock()+Constants.ManualReleaseGrace;
                State.coverageFrame=nil;
                State.allowPositioning=false;
                keeperHelper9(false);
                return false;end;end;
        local _,U,R,P=State.coverageFrame,os.clock(),v.phase=="VOLLEY"and v.state.VolleyUserId or v.owner,v.flightKey or v.owner;
        if(if _ then U>=State.coverageNextAt else not _)or _.owner~=R or _.phase~=v.phase or P~=_.flightKey or _.root~=y or _.context.goal~=V.goal or _.goalFrame~=V.goal.CFrame then 
            _=keeperHelper99(H,y,L,v,V);
            State.coverageFrame=_;
            State.coverageNextAt=U+1/Constants.CoverageUpdateHz;
        else end;
        if(if _ then U-_.readClock>Constants.CachedFrameMaxAge else not _)or not _.target.Parent or _.targetHumanoid.Health<=0 then 
            State.allowPositioning=false;
            keeperHelper9(true);
            return false;end;
        L=keeperHelper30();
        y=L.phase=="VOLLEY"and L.state.VolleyUserId or L.owner;
        if L.phase~=_.phase then 
            keeperHelper10(true);
            return false;elseif y~=_.owner then 
            keeperHelper10(true);
            return false;elseif L.ballId~=_.ballId then 
            keeperHelper10(true);
            return false;elseif(L.flightKey or L.owner)~=_.flightKey then 
            keeperHelper10(true);
            return false;
        end;
        State.allowPositioning=true;
        keeperHelper86(_,O);
        return true;
    end;
    local function keeperHelper101(H,y,L,_,v)
        local V=State.centreFrame;
        if V then 
        else 
            V={state={},flightKey="centre"};
            State.centreFrame=V;end;
        V.character=H;
        V.root=y;
        V.humanoid=L;
        V.context=_;
        V.readClock=os.clock();
        State.allowPositioning=true;
        keeperHelper86(V,v);
    end;
    local function keeperHelper102(y)
        local L=State.legitRead;
        if L then 
            if L.userId~=y then 
                local _={userId=y};
                State.legitRead=_;
                L=_;
            else end;
        else 
            local _={userId=y};
            State.legitRead=_;
            L=_;end;
        local _=(context.Resolve)("Client.Gameplay.Actions.TackleEffects");
        if _ then 
            if type(_.GetObservedChargeFill)~="function"then 
                return;end;
        else 
            return;end;
        local v,V=pcall(_.GetObservedChargeFill,y);
        if v then 
            if V==nil then 
                return;end;
        else 
            return;end;
        v=os.clock();
        if L.seenAt then 
            if v-L.seenAt>Constants.LegitReadFreshSeconds then 
                L.since=v;end;
        else 
            L.since=v;end;
        L.seenAt=v;
    end;
    local function keeperHelper103(L)
        local _=State.legitShot;
        if if _ then _.flightKey~=L.flightKey else not _ then 
            local v=L.sourceTrajectory.flightStartedAt;
            local V,O=v and math.clamp(L.at-L.lead-v,0,1)or 0,State.legitRead;
            local U,R=O~=nil and O.userId==L.lastKickerUserId and O.since~=nil and L.readClock-O.seenAt<=Constants.LegitReadFreshSeconds and O.seenAt-O.since>=Constants.LegitReadSeconds,(context.Settings).LegitReactionMs/1000;
            v=math.max(0,R-Constants.LegitFloorSlider)*0.5+(U and Constants.LegitReadFloor+math.random()*Constants.LegitReadFloorSpread or Constants.LegitBlindFloor+math.random()*Constants.LegitBlindFloorSpread);
            _={flightKey=L.flightKey,urgentAt=L.readClock+v,readyAt=L.readClock+math.max(v,R*(0.85+math.random()*0.25)-V),commit=Constants.LegitCommitSeconds+math.random()*Constants.LegitCommitSpread};
            State.legitShot=_;
        else end;
        local v=os.clock();
        if v>=_.readyAt then 
            L.legitCommit=_.commit;
            return true;end;
        if v>=_.urgentAt then 
            L.legitCommit=0;
            return true;end;
        State.nextPlanAt=math.min(State.nextPlanAt,_.urgentAt);
        return false;
    end;
    local function chooseImmediateContact(c)
        local best
        for _,name in c.Names()do
            if c.Clock()>=c.deadline then break end
            local raw=c.Plan(name)
            local assisted=c.Plan(name)
            assisted.assist=c.Assist(assisted)
            assisted.useAssist=assisted.assist~=nil
            for _,plan in {raw,assisted}do
                if plan==raw or plan.useAssist then
                    local contact=c.Contact(plan)
                    if contact and type(contact.time)=='number'and contact.time==contact.time
                        and contact.time>=0 and contact.time<c.horizon then
                        plan.contact=contact
                        if c.Clear(plan)and(not best or contact.time<best.contact.time-.0001
                            or math.abs(contact.time-best.contact.time)<=.0001
                                and(contact.clearance or 0)>(best.contact.clearance or 0))then best=plan end
                    end
                end
            end
        end
        return best
    end
    local function tryCalculatedCloseDive(frame)
        if not context.Settings.KeeperUnreachableDiveTest or frame.legit then return false end
        if frame.miss or frame.pass or frame.loose or frame.intercept then return false end
        if not keeperHelper3(frame.goalPosition)or not keeperHelper2(frame.eta)or frame.eta<=0
            or frame.eta>Modules.Dive.Constants.SaveWindowSeconds then return false end
        if not keeperHelper19(frame.character,frame.humanoid)or keeperHelper20(frame.character,frame.root)
            or State.controller or State.motionLease or State.jump or os.clock()<State.nextActionAt then return false end
        local started=os.clock()
        local horizon=math.min(frame.eta,Modules.Dive.Constants.SaveWindowSeconds)
        local samples=keeperHelper44(frame,horizon)
        local names=keeperHelper51(frame)
        -- Native ordering favours directions passing near the flight, reducing
        -- the work before an urgent contact is found. Both variants are checked.
        local ok,ordered=pcall(selectDiveDirection59,frame,names,samples)
        if ok and type(ordered)=='table'then names=ordered end
        local selected=chooseImmediateContact({Clock=os.clock,deadline=started+.002,horizon=horizon,
            Names=function()return names end,
            Plan=function(name)return selectDiveDirection52(frame,"DIVE",0,name)end,
            Assist=function(plan)return keeperHelper54(frame,plan)end,
            Contact=function(plan)return keeperHelper48(frame,plan,samples,true)end,
            Clear=function(plan)return keeperHelper64(frame,plan,samples)end})
        State.lastContactSearch={at=started,ms=(os.clock()-started)*1000,
            contact=selected and selected.contact.time,assist=selected and selected.useAssist,
            direction=selected and selected.name,eta=frame.eta}
        if not selected then return false end
        noteSave('TEST earliest verified contact selected',frame,selected)
        return launchAssistedDive85(frame,selected)
    end
    local function emergencyDiveWindow(frame,now)
        if not frame or frame.pass or frame.miss or frame.loose or frame.intercept then return false end
        local age=now-frame.readClock
        if age<0 or age>.09 then return false end
        local remaining=frame.eta-age
        -- An unverified direction cannot justify committing for a distant curl.
        -- Verified native-contact plans retain their normal timing search.
        return remaining>0 and remaining<=Constants.WaitLaunchReserveSeconds+2*Constants.SampleStep
    end
    local function tryUnconfirmedNativeDive(frame)
        if not context.Settings.KeeperUnreachableDiveTest then return false end
        if not frame or frame.miss or frame.pass or frame.loose or frame.intercept then return false end
        if not keeperHelper3(frame.goalPosition)or not keeperHelper2(frame.eta)or frame.eta<=0 then return false end
        if frame.eta>Modules.Dive.Constants.SaveWindowSeconds then return false end
        if not emergencyDiveWindow(frame,os.clock())then return false end
        if not keeperHelper19(frame.character,frame.humanoid)or keeperHelper20(frame.character,frame.root)then return false end
        if State.controller or State.motionLease or State.jump or os.clock()<State.nextActionAt then return false end
        local current=frame
        local packet,world=Modules.Renderer.GetAuthoritativeMovementState()
        local age=os.clock()-frame.readClock
        if age<0 or age>.002 or world~=frame.world
            or not keeperHelper32(frame.sourceTrajectory,keeperHelper31(packet))
            or (frame.root.Position-frame.rootCF.Position).Magnitude>.05 then
            current=readFlightFrame37(frame.character,frame.root,frame.humanoid)
        end
        if not current or current.flightKey~=frame.flightKey or current.context.goal~=frame.context.goal then return false end
        if current.miss or current.pass or current.loose or current.intercept then return false end
        if not flightSaveAllowed(current,false)or not commitWindowOpen(current,os.clock())then return false end
        if not emergencyDiveWindow(current,os.clock())then return false end
        local at=math.min(current.eta,Modules.Dive.Constants.SaveWindowSeconds)
        local point=Modules.Physics.GetStateAtTime(current.state,current.at+at,current.world,{})
        local target=point and point.Position or current.goalPosition
        if not keeperHelper3(target)then return false end
        local desired=keeperHelper1(target-current.root.Position)
        if desired.Magnitude<.001 then desired=current.context.forward end
        desired=desired.Unit
        local chosenName,best=nil,-math.huge
        local basis,look=keeperHelper49(current)
        for _,name in keeperHelper51(current)do
            local choice=Modules.Dive.GetDirectionChoiceByName(name)
            local direction=Modules.Dive.GetWorldDirection(choice,basis,look)
            local alignment=direction:Dot(desired)
            if alignment>best then chosenName,best=name,alignment end
        end
        local chosen=chosenName and selectDiveDirection52(current,"DIVE",0,chosenName)
        if not chosen then return false end
        State.unconfirmedDiveAttempts=(State.unconfirmedDiveAttempts or 0)+1
        State.lastTestDive={readAt=current.readClock,sendAt=os.clock(),serverNow=context.World:GetServerTimeNow(),
            packetAt=current.source and current.source.UpdatedAt,eta=current.eta,
            goalTime=current.goalTime,direction=chosen.name,target=tostring(target),
            keeper=tostring(current.root.Position)}
        noteSave('TEST immediate goal Dive before contact search',current,chosen)
        local nativeStarted=os.clock()
        State.lastTestDive.prepareMs=(nativeStarted-current.readClock)*1000
        local ok,accepted=keeperHelper83(current.character,chosen,current.cameraCF,current.look)
        State.lastTestDive.nativeCallMs=(os.clock()-nativeStarted)*1000
        State.lastTestDive.accepted=ok and accepted==true
        if not ok then error(accepted)end
        if not accepted then
            noteSave('TEST native dive rejected by game',current,chosen)
            return false
        end
        State.unconfirmedDiveAccepted=(State.unconfirmedDiveAccepted or 0)+1
        State.nextActionAt=math.max(State.nextActionAt,os.clock()+Modules.Dive.Constants.RepeatDelaySeconds)
        State.pending=nil;State.nextPlanAt=0;State.allowPositioning=false
        noteSave('TEST native dive accepted without predicted contact',current,chosen)
        return true
    end
    local function keeperHelper104(_)
        State.lastDecision='checking';
        keeperHelper16();
        restoreMovement14();
        local v=(context.Player).Character;
        local V,O=v and(v:FindFirstChildOfClass("Humanoid")),v and(v:FindFirstChild("HumanoidRootPart"));
        if(if O then not V else not O)or V.Health<=0 then 
            if keeperHelper82()then 
                releaseQueuedJump81(false);end;
            return;end;
        if v~=State.lastChar then 
            if keeperHelper82()then 
                releaseQueuedJump81(false);
            else 
                keeperHelper10(false);end;
            State.jump=nil;
            State.pending=nil;
            State.currentContext=nil;
            State.lastChar=v;
            State.ballPhase=nil;end;
        if not(Modules.Match.IsGoalkeeperCharacter(v))then 
            noteSave('not goalkeeper');
            if keeperHelper82()then 
                releaseQueuedJump81(true);end;
            return;end;
        State.wasKeeper=true;
        local a=keeperHelper11();
        if a then 
            State.nextActionAt=math.max(State.nextActionAt,a+Modules.Dive.Constants.RepeatDelaySeconds);end;
        a=keeperHelper77(v,O,V);
        if keeperHelper79(nil)then 
            releaseQueuedJump18();end;
        if os.clock()<State.manualActionUntil then 
            keeperHelper10(false);
            return;end;
        local S=keeperHelper30();
        local N=S.flightKey or S.owner;
        if S.phase~=State.ballPhase or S.ballId~=State.ballId or N~=State.ballFlight then 
            keeperHelper10(true);
            State.ballPhase,State.ballId=S.phase,S.ballId;
            State.ballFlight=N;end;
        N=keeperHelper21(O,S.state);
        if not N then 
            keeperHelper10(true);
            releaseQueuedJump18();
            State.currentContext=nil;
            return;end;
        if State.currentContext and(State.currentContext.goal~=N.goal or State.currentContext.team~=N.team)then 
            keeperHelper10(true);
            releaseQueuedJump18();end;
        State.currentContext=N;
        if keeperHelper79(S)then 
            releaseQueuedJump18();end;
        if a then 
            if State.jump then 
                State.allowPositioning=false;
                return;end;end;
        if State.controller then
            noteSave('dive already active');State.allowPositioning=false;
            keeperHelper9(false);return;end;
        if keeperHelper20(v,O)then 
            noteSave('native movement or action block');keeperHelper10(false);
            return;end;
        if Input:GetFocusedTextBox()then 
            keeperHelper10(true);
            return;end;
        if S.phase~="MOVEMENT"then 
            State.lastFrame=nil;
            if S.phase=="OWNED"then 
                local t,M=pcall(keeperHelper96,v,O,V,S);
                if t then 
                    if M then 
                        State.coverageFrame=nil;
                        return;end;
                else 
                    State.rushFailed=true;State.rushRetryAt=os.clock()+1;end;end;
            a=(context.Settings).KeeperStyle=="Legit"and(S.phase=="OWNED"or S.phase=="VOLLEY");
            if a then 
                if S.owner~=(context.Player).UserId then 
                    local t=S.owner or S.state and S.state.VolleyUserId;
                    if type(t)=="number"then 
                        keeperHelper102(t);end;
                    if (context.Settings).KeeperTrackBall then
                        local ok,moving=pcall(updateCoverage100,v,O,V,S,N,_);
                        if ok and moving then return end;
                    end;
                    keeperHelper101(v,O,V,N,_);
                    return;end;end;
            if S.phase=="OWNED"or S.phase=="VOLLEY"then 
                local j,t=pcall(updateCoverage100,v,O,V,S,N,_);
                if j then 
                    if t then 
                        return;end;
                else 
                    State.coverageFailed=true;State.coverageRetryAt=os.clock()+.25;
                    keeperHelper10(true);end;
            else 
                keeperHelper10(true);end;
            State.allowPositioning=false;
            keeperHelper9(true);
            return;end;
        a=State.lastFrame;
        if a and(a.flightKey~=S.flightKey or a.world~=S.world or a.root~=O)then 
            keeperHelper10(true);
            a=nil;
        else end;
        if a then 
            if keeperHelper33(a,S)then 
                State.nextPlanAt=0;end;end;
        if os.clock()<State.nextPlanAt then 
            if State.allowPositioning and a then 
                keeperHelper86(a,_);elseif State.ownedMove then 
                keeperHelper9(true);
            end;
            return;end;
        S=readFlightFrame37(v,O,V);
        State.lastFrame=S;
        if not S then 
            keeperHelper10(true);
            return;end;
        State.currentContext=S.context;
        S.plannerAnchor=os.clock();
        State.nextPlanAt=keeperHelper34(S);
        v=S.eta;
        if not flightSaveAllowed(S,(context.Settings).KeeperReactToMisses)or not keeperModeAllows(context.Settings,S,'flight')then
            noteSave('free flight is not a goal threat',S);
            State.allowPositioning=S.legit or (context.Settings).KeeperTrackBall and (context.Settings).KeeperFollowFreeBall or (context.Settings).KeeperPositionMode~="Incoming Shots";
            keeperHelper86(S,_);return;
        end;
        if tryCalculatedCloseDive(S)or tryUnconfirmedNativeDive(S)then return end;
        if if v then S.eta<=0 else not v then 
            noteSave('no current goal crossing',S);
            State.allowPositioning=S.legit or (context.Settings).KeeperTrackBall and (context.Settings).KeeperFollowFreeBall or (context.Settings).KeeperPositionMode~="Incoming Shots";
            keeperHelper86(S,_);
            return;end;
        if S.eta>Constants.PredictionHorizon then 
            if not(S.loose)then 
                if not(S.intercept)then 
                    State.allowPositioning=true;
                    keeperHelper86(S,_);
                    return;end;end;end;
        if S.legit then 
            if not(keeperHelper103(S))then 
                State.allowPositioning=false;
                keeperHelper9(true);
                return;end;end;
        State.allowPositioning=false;
        O=if S.loose then(selectDiveDirection71(S))else(keeperHelper75(S));
        keeperHelper35(S,O);
        noteSave(O and 'contact plan selected' or 'no reachable safe contact',S,O);
        if not O and tryUnconfirmedNativeDive(S)then return end;
        a=os.clock();
        State.nextPlanAt=planDeadline(S,keeperHelper34(S),a,Constants.PlannerCostRatio,Constants.SampleStep);
        if O and O.kind=="HOLD"then 
            keeperHelper78(S);elseif if O then os.clock()<State.nextActionAt else not O then 
            State.allowPositioning=true;
            keeperHelper86(S,_);elseif O.kind~="JUMP_DIVE"and O.delay>0 then
            State.nextPlanAt=math.min(State.nextPlanAt,S.readClock+O.delay);
            State.allowPositioning=true;keeperHelper86(S,_);
            elseif O.kind=="JUMP"or O.kind=="JUMP_DIVE"then
            requestJump76(S,O);elseif not(launchAssistedDive85(S,O))then 
            if not(State.allowPositioning)then 
                keeperHelper9(true);end;
        end;
    end;
    local function keeperHelper105(g,S)
        if g.UserInputType==Enum.UserInputType.Touch then 
            State.touches[g]=true;end;
        if S then 
            return;elseif not(State.wasKeeper)then 
            return;
        end;
        for j,W in m,nil,nil do 
            j,S=pcall(Modules.Keybinds.Matches,W,g);
            if j then 
                if S then 
                    State.manualActionUntil=os.clock()+0.3;
                    State.allowPositioning=false;
                    keeperHelper9(false);
                    return;end;end;end;
    end;
    local packetStep
    local packetQueued=false
    local function queuePacketStep(packet)
        if type(packet)~='table'or(packet.Kind~='Movement'and packet.Kind~='Owned')then return end
        if packet.BallId~=Modules.Renderer.GetMatchBallId()or packetQueued then return end
        packetQueued=true
        local receivedAt=os.clock()
        task.defer(function()
            packetQueued=false
            if not context.Runtime.Running or not context.Settings.AutoGoalkeeper or not State.connected or not packetStep then return end
            State.lastPacketWake={receivedAt=receivedAt,runAt=os.clock(),kind=packet.Kind}
            State.packetWakes=(State.packetWakes or 0)+1
            State.nextPlanAt=0
            packetStep(0)
        end)
    end
    local function keeperHelper106()
        if State.connected then return true end;
        if State.connecting or os.clock()<(State.nextConnectAt or 0)then return false end;
        local attempt={};
        local pending,reason={},nil;
        State.connecting=attempt;
        local function attach(signal,callback)
            pending[#pending+1]=signal:Connect(callback);
        end;
        local ok,ready=pcall(function()
            local remotes=(context.ReplicatedStorage):FindFirstChild("Remotes");
            local ball=remotes and remotes:FindFirstChild("Ball");
            local stateEvent=ball and ball:FindFirstChild("State");
            local tackleEvent=ball and ball:FindFirstChild("Tackle");
            if not stateEvent or not tackleEvent then
                reason="Waiting for Remotes.Ball."..(not stateEvent and "State"or"Tackle");return false;
            end;
            local resolved={};
            for key,path in l do
                resolved[key]=(context.Resolve)(path);
                if not resolved[key]then reason="Waiting for "..path;return false end;
            end;
            if State.connecting~=attempt then return false end;
            for key,value in resolved do Modules[key]=value end;
            attach(Input.InputBegan,keeperHelper105);
            attach(Input.InputChanged,function(input)
                if input.KeyCode==Enum.KeyCode.Thumbstick1 then State.stick=Vector2.new(input.Position.X,input.Position.Y)end;
            end);
            attach(Input.InputEnded,function(input)
                State.touches[input]=nil;
                if input.KeyCode==Enum.KeyCode.Thumbstick1 then State.stick=Vector2.zero end;
            end);
            attach(Input.WindowFocusReleased,function()
                State.focused,State.stick=false,Vector2.zero;table.clear(State.touches);
            end);
            attach(Input.WindowFocused,function()
                State.focused=true;State.manualUntil=os.clock()+Constants.ManualReleaseGrace;State.nextPlanAt=0;
            end);
            attach(stateEvent.OnClientEvent,function(packet)
                (context.Protect)(keeperHelper87,packet)
                queuePacketStep(packet)
            end);
            attach(tackleEvent.OnClientEvent,function(packet)(context.Protect)(keeperHelper88,packet)end);
            return true;
        end);
        local current=State.connecting==attempt;
        if current then State.connecting=nil end;
        if ok and ready and current then
            State.connections=pending;State.connected=true;
            State.unavailable=nil;State.initReason=nil;State.nextConnectAt=0;
            return true;
        end;
        for _,connection in pending do pcall(connection.Disconnect,connection)end;
        if current then
            State.connected=nil;State.unavailable=true;
            State.initReason=tostring(reason or(not ok and ready)or"Keeper initialization interrupted"):sub(1,300);
            State.lastDecision="waiting for goalkeeper dependencies";
            State.nextConnectAt=os.clock()+Constants.RuntimeErrorRetrySeconds;
        end;
        return false;
    end;
    packetStep=function(l)
        if State.busy then
            return;elseif os.clock()<State.retryAt then
            return;elseif not(keeperHelper106())then
            return;
        end;
        if State.failed then
            State.failed=nil;
            State.pending=nil;
            State.nextPlanAt=0;
            State.recoveryAttempts=(State.recoveryAttempts or 0)+1;
        end;
        State.busy=true;
        local priorIdentity;
        -- Getter, elevation and planner share one error boundary. Even a native
        -- identity API error must reach the cleanup below and release busy.
        local x,runtimeError=pcall(function()
            if context.SetIdentity and context.GetIdentity then
                local identity=context.GetIdentity();
                if type(identity)=='number'and identity==identity and math.abs(identity)<math.huge then
                    priorIdentity=identity;
                    context.SetIdentity(2);
                end;
            end;
            keeperHelper104(l);
        end);
        if priorIdentity~=nil then
            local restored,restoreError=pcall(context.SetIdentity,priorIdentity);
            if not restored then
                x=false;runtimeError='identity restore: '..tostring(restoreError);
            end;
        end;
        State.busy=false;
        if x then
            State.failures=0;
            State.retryAt=0;
            return;
        end;
        State.failures=State.failures+1;
        State.lastRuntimeError=tostring(runtimeError):sub(1,300);
        State.runtimeErrorCount=(State.runtimeErrorCount or 0)+1;
        State.retryAt=os.clock()+math.min(2,Constants.RuntimeErrorRetrySeconds*2^math.min(State.failures-1,3));
        (context.Protect)(finishMotionLease15,false);
        (context.Protect)(releaseQueuedJump81,true);
        if State.failures>=Constants.RuntimeErrorLimit then
            State.failed=true;
        end;
    end;
    local stepProtected107=packetStep
    local function keeperHelper108()
        State.connecting=nil;State.unavailable=nil;State.initReason=nil;State.nextConnectAt=0;
        for w,w in State.connections,nil,nil do 
            w:Disconnect();end;
        table.clear(State.connections);
        if State.connected then 
            (context.Protect)(finishMotionLease15,false);
            (context.Protect)(releaseQueuedJump81,true);end;
        State.connected=nil;
        State.failed=nil;
        State.rushFailed=nil;
        State.coverageFailed=nil;
        State.failures=0;
        State.retryAt=0;
        State.focused,State.stick=true,Vector2.zero;
        table.clear(State.touches);
    end;
    local function keeperHelper109()
        if not State.connected then State.unavailable=nil;State.nextConnectAt=0 end;
        State.rushFailed=nil;
        State.coverageFailed=nil;
        if State.connected then 
            (context.Protect)(keeperHelper10,true);end;
    end;
    return stepProtected107,keeperHelper108,keeperHelper109,{
        State=State,Constants=Constants,
        Maintain=function()
            keeperHelper16();restoreMovement14();
            if not(context.Settings).AutoGoalkeeper then
                if State.jump then
                    if State.jump.phase=="QUEUED"then keeperHelper80(State.jump);end;
                    keeperHelper17();
                    State.jump=nil;
                end;
                if State.jumpBlockOwned then
                    State.jumpBlockOwned=not pcall(Modules.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",false);
                end;
            end;
        end,
        HasManualMovement=hasManualMovement5,
    };
end

 end)()
 -- Returns the original step, full cleanup and reset-plans functions.
 return construct()
end

end)()
return function(oldContext)
 local context={Automation=oldContext[1],HasOwnedBall=oldContext[2],Player=oldContext[3],
  Runtime=oldContext[4],Settings=oldContext[5],World=oldContext[6],FriendCache=oldContext[7],
  Players=oldContext[8],Resolve=oldContext[9],ReplicatedStorage=oldContext[10],Protect=oldContext[11],
  SetIdentity=setthreadidentity or setidentity,GetIdentity=getthreadidentity or getidentity}
 local step,stop,refresh,handle=construct(context)
 local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge end
 local function configure()
  -- Expose the original constants through Forbidden's existing controls.
  local ms=context.Settings.KeeperSaveReserveMs
  handle.Constants.GoalMarginSeconds=(finite(ms)and math.clamp(ms,0,200)or 45)/1000
  local range=context.Settings.KeeperCloseRange
  handle.Constants.RushRange=finite(range)and math.clamp(range,3,25)or 12
 end
 configure()
 return{Step=function(dt)configure();return step(dt)end,Stop=stop,Refresh=function()configure();return refresh()end,
  Maintain=handle.Maintain,HasManualMovement=handle.HasManualMovement,State=handle.State,Source='ordinary-2026-11-29',OriginalBootstrapRecovered=false,
  Parameters=function()return{SaveReserveMs=handle.Constants.GoalMarginSeconds*1000,CloseRange=handle.Constants.RushRange}end}
end
end)()

local env=getgenv()
local players=game:GetService('Players')
local player=players.LocalPlayer
local replicated=game:GetService('ReplicatedStorage')
local modules,missing={},{}
local function resolve(path)
    if modules[path] then return modules[path] end
    local object=replicated
    for part in path:gmatch('[^.]+') do
        object=object and object:FindFirstChild(part)
    end
    if not object or not object:IsA('ModuleScript') then return nil end
    local ok,value=pcall(require,object)
    if not ok then error('Cannot load '..path..': '..tostring(value)) end
    modules[path]=value
    return value
end
for _,path in {"Client.Gameplay.Actions.Dodge","Client.Gameplay.Actions.GoalkeeperDivePresentation","Client.Gameplay.Actions.SlideTackleInput","Client.Gameplay.Actions.TackleEffects","Client.Gameplay.ActorTeams","Client.Gameplay.Ball.Renderer","Client.Gameplay.KickoffFreeze","Client.Gameplay.Player.GoalkeeperRole","Client.Gameplay.Player.Movement","Client.Gameplay.PracticeSession","Client.Gameplay.Replay.GoalReplay","Client.Player.CharacterMotionSmoothing","Modules.Actions.ActionCommands","Modules.Actions.ActionLocks","Modules.Actions.ActionMotion","Modules.Actions.ActionRemoteProtocol","Modules.Actions.Dodge","Modules.Actions.GoalkeeperActions","Modules.Actions.GoalkeeperDive","Modules.Actions.GoalkeeperDiveAssist","Modules.Actions.RainbowFlick","Modules.Ball.Carry","Modules.Ball.Physics","Modules.Ball.VolleyLockOn","Modules.Characters.Actors","Modules.Characters.CharacterControllers","Modules.Characters.CharacterMotion","Modules.Characters.CombatHitboxes","Modules.Characters.Grounding","Modules.Characters.Ragdoll","Modules.Gameplay.GoalkeeperPrediction","Modules.Gameplay.HitboxSettings","Modules.Gameplay.Keybinds","Modules.Gameplay.MatchSettings"} do
    if not resolve(path) then missing[#missing+1]=path end
end
assert(#missing==0,'Missing game modules: '..table.concat(missing,', '))
local renderer=resolve('Client.Gameplay.Ball.Renderer')
local match=resolve('Modules.Gameplay.MatchSettings')
assert(type(renderer.IsBoundBallOwnedBy)=='function' and type(renderer.GetBallOwnedBy)=='function','Ball ownership API changed')
assert(type(match.IsGoalkeeperCharacter)=='function','Goalkeeper role API changed')
local nativePlayerModule=game:GetService('StarterPlayer'):FindFirstChild('PlayerModule')
if not nativePlayerModule then
 local scripts=player:FindFirstChild('PlayerScripts');nativePlayerModule=scripts and scripts:FindFirstChild('PlayerModule')
end
local nativeControlModule=nativePlayerModule and nativePlayerModule:FindFirstChild('ControlModule')
assert(nativeControlModule,'Keeper: native ControlModule unavailable')
-- Direct load from our caller. The game's GetControls wrapper cannot require
-- this engine module under its own restricted RobloxScript context.
local bridgeNativeControls=require(nativeControlModule)
assert(type(bridgeNativeControls.calculateRawMoveVector)=='function','Keeper: native movement conversion unavailable')
local retiredTests={}
for _,key in {'ForbiddenKeeperRestored','OrdinaryAssembledKeeper'}do
 local oldTest=env[key]
 if oldTest and not retiredTests[oldTest]and type(oldTest.Destroy)=='function'then
  oldTest.Destroy();retiredTests[oldTest]=true
 end
 if retiredTests[oldTest]then env[key]=nil end
end
local previous=env.KaliRecoveredKeeper
local savedKeeperSettings=previous and table.clone(previous.Settings)or vikiPreviousKeeper
if previous and type(previous.Destroy)=='function' then previous.Destroy() end
-- These are adapter defaults, not a claim to recover the original UI preset.
local settings={
    AutoGoalkeeper=true,KeeperStyle='Blatant',KeeperDecisionMode='Dynamic',KeeperDangerDepth=20,KeeperPositionMode='Incoming Shots',
    KeeperMissMargin=1,LegitReactionMs=140,AutoTackleLead=100,
    KeeperFriendCheck=false,KeeperReactToMisses=false,KeeperDiveFilter='All',
    KeeperBackRecovery=true,KeeperTryEveryShot=false,KeeperHighBallJumps=true,
    KeeperJumpThenDive=true,KeeperAutoPosition=true,KeeperTrackBall=true,KeeperFollowFreeBall=true,KeeperManualFirst=true,
    KeeperPreShotCoverage=true,KeeperCloseRush=true,KeeperRushOut=false,KeeperCloseRange=12,KeeperCarrierSilentAim=true,
    KeeperSaveReserveMs=45,KeeperLeadUnitsV9=false,KeeperPassPolicyR73=false,
}
if savedKeeperSettings then for k,v in savedKeeperSettings do if type(settings[k])==type(v)then settings[k]=v end end end
-- The old hidden adapter default was in seconds despite a percent formula.
-- Other explicit lead values and all visible settings are retained.
if not settings.KeeperLeadUnitsV9 and settings.AutoTackleLead==.1 then settings.AutoTackleLead=100 end
settings.KeeperLeadUnitsV9=true
settings.KeeperReactToMisses=false -- automatic saves require an actual goal crossing
if not settings.KeeperPassPolicyR73 then settings.KeeperReactToMisses=false;settings.KeeperPassPolicyR73=true end
local lifecycle={Running=true}
local automation={}
local errors={}
local function protected(callback,...)
    local ok,value=pcall(callback,...)
    if not ok then
        errors[#errors+1]=tostring(value)
        if #errors<=5 then warn('[recovered-keeper] '..tostring(value)) end
    end
    return ok,value
end
local function possession()
    if not player.Character then return false end
    local ok,value=pcall(renderer.IsBoundBallOwnedBy,player.UserId)
    if ok and value then return true end
    local ok2,value2=pcall(renderer.GetBallOwnedBy,player.UserId)
    return ok2 and value2~=nil
end
local context={automation,possession,player,lifecycle,settings,workspace,{},players,resolve,replicated,protected}
-- Factory optional thread identity setters are intentionally absent: require works in this client.
local controller=createKeeper(context)
local nativeState=controller.State
if not nativeState and type(getupvalues)=='function' then
    for _,value in getupvalues(controller.Step) do
        if type(value)=='table' and type(rawget(value,'failures'))=='number' and rawget(value,'connections') then
            nativeState=value;break
        end
    end
end
local connection,inputConnection
local destroyed=false
local steps=0
local createKeeperInputBridge=(function()
-- Translate a keeper-owned movement request into the game's current IAS input.
-- Humanoid:Move is not sufficient when the native controller ignores it.
return function(c)
 local binding,action,last,closed,connection
 local retryAt=0
 local stats={writes=0,releases=0,errors=0,reason='idle'}
 local function stop(reason)
  if binding then
   pcall(function()binding:Fire(Vector2.zero)end)
   binding:Destroy();binding,action,last=nil,nil,nil
   stats.releases+=1
  end
  stats.reason=reason or'idle'
 end
 local function step()
  if closed or c.Clock()<retryAt then return end
  local model,move,reason=c.Request()
  if not model or not move then stop(reason);return end
  local target=c.ResolveAction()
  if not target or not target.Enabled or not c.ContextEnabled(target)then stop('move action unavailable');return end
  local value=c.ToInput(model,move)
  if not value or value.Magnitude<.005 then stop('no directional input');return end
  if action~=target or not binding or binding.Parent~=target then
   stop('rebinding')
   binding=c.CreateBinding(target);action=target
  end
  if not last or (last-value).Magnitude>.0001 then
   binding:Fire(value);last=value;stats.writes+=1
  end
  stats.reason='keeper movement input'
 end
 connection=c.Signal:Connect(function()
  local ok,error=pcall(step)
  if not ok then
   retryAt=c.Clock()+.25
   stats.errors+=1;stats.lastError=tostring(error):sub(1,350)
   stop('movement input error')
  end
 end)
 local api={Stats=stats}
 function api.Stop(reason)stop(reason)end
 function api.Status()return{active=binding~=nil,writes=stats.writes,releases=stats.releases,errors=stats.errors,reason=stats.reason,lastError=stats.lastError}end
 function api.Destroy()
  if closed then return end;closed=true
  connection:Disconnect();stop('unloaded')
 end
 return api
end

end)()
local inputBridge=createKeeperInputBridge({
 Clock=os.clock,
 Signal=game:GetService('RunService').PreSimulation,
 Request=function()
  if destroyed or not lifecycle.Running or not settings.AutoGoalkeeper or not settings.KeeperAutoPosition then return nil,nil,'disabled'end
  if not nativeState or nativeState.failed or not nativeState.focused then return nil,nil,'keeper unavailable'end
  local model=player.Character
  local humanoid=model and model:FindFirstChildOfClass('Humanoid')
  if not humanoid or humanoid.Health<=0 or not match.IsGoalkeeperCharacter(model)then return nil,nil,'not goalkeeper'end
  -- Keep the old native path for characters using the legacy state machine.
  if humanoid.EvaluateStateMachine then return nil,nil,'legacy movement'end
  if renderer.GetOwnedUserId()==player.UserId then return nil,nil,'own ball'end
  if not nativeState.allowPositioning or not nativeState.ownedMove or nativeState.moveCharacter~=model then return nil,nil,'no position request'end
  if nativeState.controller or nativeState.jump or nativeState.motionLease then return nil,nil,'save in progress'end
  local p=env.ForbiddenPassAssist;if p and p.IsOffensiveBusy()then return nil,nil,'ball action priority'end
  local shot=env.KaliRecoveredShotAim
  if shot and shot.IsOwnVolleyCombo and shot.IsOwnVolleyCombo()then return nil,nil,'Q priority'end
  local now=os.clock()
  if now<(nativeState.manualActionUntil or 0)then return nil,nil,'manual action'end
  local uis=game:GetService('UserInputService')
  if uis:GetFocusedTextBox()then return nil,nil,'typing'end
  if settings.KeeperManualFirst then
   if now<(nativeState.manualUntil or 0)or controller.HasManualMovement()then return nil,nil,'manual movement'end
  end
  local cc=resolve('Modules.Characters.CharacterControllers')
  local movement=resolve('Client.Gameplay.Player.Movement')
  if cc.IsSuspended(model)or not cc.IsLanded(model,humanoid)or #movement.GetZeroWalkSpeedSources()>0 then return nil,nil,'movement blocked'end
  return model,nativeState.ownedMove
 end,
 ResolveAction=function()
  local pm=game:GetService('StarterPlayer'):FindFirstChild('PlayerModule')
  if not pm then
   local scripts=player:FindFirstChild('PlayerScripts');pm=scripts and scripts:FindFirstChild('PlayerModule')
  end
  local contexts=pm and pm:FindFirstChild('InputContexts')
  local context=contexts and contexts:FindFirstChild('CharacterContext')
  local action=context and context:FindFirstChild('MoveAction')
  return action and action:IsA('InputAction')and action.Type==Enum.InputActionType.Direction2D and action or nil
 end,
 ContextEnabled=function(action)
  local context=action:FindFirstAncestorWhichIsA('InputContext')
  return context and context.Enabled==true
 end,
 ToInput=function(model,move)
  local humanoid=model:FindFirstChildOfClass('Humanoid')
  local controls=bridgeNativeControls
  local right=controls:calculateRawMoveVector(humanoid,Vector3.new(1,0,0))
  local forward=controls:calculateRawMoveVector(humanoid,Vector3.new(0,0,-1))
  local flat=Vector3.new(move.X,0,move.Z)
  if flat.Magnitude>1 then flat=flat.Unit end
  return Vector2.new(flat:Dot(right),flat:Dot(forward))
 end,
 CreateBinding=function(action)
  local binding=Instance.new('InputBinding')
  binding.Name='ForbiddenKeeperMoveV29'
  binding.Type=Enum.InputBindingType.Scriptable
  binding.Parent=action
  return binding
 end,
})

settings.KeeperUnreachableDiveTest=true
local api={Settings=settings,Controller=controller,Errors=errors,Version='2026-12-04-r102-keeper-high-ball-timing-test'}
function api.Status()
 return{decision=nativeState.lastDecision,trajectoryRelocks=nativeState.trajectoryRelocks or 0,latchedCatches=nativeState.latchedCatches or 0,
  runtimeError=nativeState.lastRuntimeError,recoveryError=nativeState.lastRecoveryError,
  trajectoryRelockErrors=nativeState.trajectoryRelockErrors or 0,trajectoryRelockError=nativeState.lastTrajectoryRelockError,
  waitingForDependencies=nativeState.unavailable==true,initializationError=nativeState.initReason,
  testDive=nativeState.lastTestDive,contactSearch=nativeState.lastContactSearch,
  packetWakes=nativeState.packetWakes,lastPacketWake=nativeState.lastPacketWake,
  cooldown=math.max(0,nativeState.nextActionAt-os.clock()),
 enabled=lifecycle.Running and settings.AutoGoalkeeper,destroyed=destroyed,steps=steps,
  movementInput=inputBridge.Status(),isKeeper=player.Character~=nil and match.IsGoalkeeperCharacter(player.Character),
  connected=nativeState.connected==true,failed=nativeState.failed==true,failures=nativeState.failures or 0,
  errors=#errors+(nativeState.failures or 0),phase=nativeState.ballPhase,walking=automation.keeperWalking~=nil,
  closeRush=settings.KeeperCloseRush,closeRangeStuds=settings.KeeperCloseRange,decisionMode=settings.KeeperDecisionMode,dangerDepth=settings.KeeperDangerDepth,
  saveReserveMs=settings.KeeperSaveReserveMs,style=settings.KeeperStyle,trackBall=settings.KeeperTrackBall,followFreeBall=settings.KeeperFollowFreeBall,
  source='ordinary-2026-11-29',fullOrdinaryController=true,originalHubBootstrapRecovered=false}
end
function api.Diagnostics()
 local rows={};for _,row in pairs(nativeState.decisions or {})do rows[#rows+1]=table.clone(row)end
 table.sort(rows,function(a,b)return a.sequence<b.sequence end);return rows
end
function api.ProbeCloseCarrier()
 return{enabled=settings.KeeperCloseRush,range=settings.KeeperCloseRange,
  reason='original ordinary carrier planner',actionsSent=false}
end
function api.IsExecutingDive()return automation.keeperDiving==true or nativeState~=nil and nativeState.motionLease~=nil end
function api.SetEnabled(enabled)
    assert(not destroyed,'Controller was destroyed; run the script again')
    settings.AutoGoalkeeper=enabled==true
    if not settings.AutoGoalkeeper then inputBridge.Stop('disabled')end;controller.Refresh()
    print('[recovered-keeper] '..(settings.AutoGoalkeeper and 'ON' or 'OFF'))
end
function api.Destroy()
    if destroyed then return end
    destroyed=true;lifecycle.Running=false;settings.AutoGoalkeeper=false
    inputBridge.Destroy()
    if connection then connection:Disconnect() end
    if inputConnection then inputConnection:Disconnect() end
    controller.Stop()
    if env.KaliRecoveredKeeper==api then env.KaliRecoveredKeeper=nil end
end
env.KaliRecoveredKeeper=api
local function offenseBusy()
 local p=env.ForbiddenPassAssist
 if p and type(p.IsKeeperActionBlocked)=='function'then return p.IsKeeperActionBlocked()end
 return p and type(p.IsOffensiveBusy)=='function'and p.IsOffensiveBusy()or false
end
local betaComboPaused=false
connection=game:GetService('RunService').Heartbeat:Connect(function(dt)
    if not lifecycle.Running then return end
    if not settings.AutoGoalkeeper then protected(controller.Maintain,dt);return end
    local shot=env.KaliRecoveredShotAim
    if offenseBusy()or shot and shot.IsOwnVolleyCombo and shot.IsOwnVolleyCombo()then
        if not betaComboPaused then controller.Stop();betaComboPaused=true end
        return
    elseif betaComboPaused then controller.Refresh();betaComboPaused=false end
    steps+=1
    local ok=protected(controller.Step,dt)
    if not ok then api.SetEnabled(false) end
end)
inputConnection=game:GetService('UserInputService').InputBegan:Connect(function(input,processed)
    if env.ForbiddenUI then return end
    if processed then return end
    if input.KeyCode==Enum.KeyCode.F8 then api.SetEnabled(not settings.AutoGoalkeeper) end
    if input.KeyCode==Enum.KeyCode.F9 then api.Destroy() end
end)
task.delay(2,function()
    if not destroyed then print('[recovered-keeper-status] '..game:GetService('HttpService'):JSONEncode(api.Status())) end
end)
print('[recovered-keeper] Installed. F8 toggle; F9 unload. Goalkeeper role required.')
return api

end)()
end

if not getgenv().ForbiddenDiveAim or getgenv().ForbiddenDiveAim.Version~='2026-12-03-r64-fresh-dive-flight' then
(function()
local createRecoveredDive=(function()
local DiveFactories=(function()
-- Recovered fresh ordinary KaliHub Dive dependencies; not a standalone feature.
-- Original initialization / plan creation are still being recovered.
-- Bindings must be supplied explicitly; loading this file performs no game actions.
local Factories={}
Factories.Finite=function(__ordinaryBindings)
return function(r29)
local r2 = __ordinaryBindings[1][109]
local r1 = type(r29) == r2
if r1 then
	r1 = r29 == r29
	if r1 then
		local r3 = math.huge
		return math.abs(r29) < r3
	end
end
return r1
end
end
Factories.Clock=function(__ordinaryBindings)
return function()
local r9 = __ordinaryBindings[1]("Client.Player.CharacterMotionSmoothing")
local r2, r3 = pcall(r9 and r9.GetSmoothedServerTime)
if r2 then
	if __ordinaryBindings[2](r3) then
		return r3
	end
end
return __ordinaryBindings[3]:GetServerTimeNow()
end
end
Factories.StopAfterCatch=function(__ordinaryBindings)
return function(r16)
local r7 = __ordinaryBindings[1]("Client.Gameplay.Ball.Renderer")
if r7 then
	local r1, r2 = pcall(r7.GetOwnedUserId)
	if r1 then
		if r2 ~= nil then
			return r2 == __ordinaryBindings[3].UserId
		end
	end
	local r1_1, r2_1 = pcall(r7.GetAuthoritativeMovementState)
	if r1_1 then
		local r5 = __ordinaryBindings[2][44]
		r1_1 = type(r2_1) == r5
		if r1_1 then
			r1_1 = r2_1.LastKickerUserId == __ordinaryBindings[3].UserId
			if r1_1 then
				r1_1 = __ordinaryBindings[4](r2_1.FlightStartedAt)
				if r1_1 then
					return r2_1.FlightStartedAt >= r16.pressedAt
				end
			end
		end
	end
	return r1_1
end
return __ordinaryBindings[2][168]
end
end
Factories.StopInvalidContact=function(__ordinaryBindings)
return function(r30, r31)
local r6 = __ordinaryBindings[1]("Client.Gameplay.Ball.Renderer")
if r6 then
	local r1, r2 = pcall(r6.GetOwnedUserId)
	if r1 then
		if r2 ~= nil then
			return false
		end
		local r1_1, r2_1 = pcall(r6.GetAuthoritativeMovementState)
		local r4 = r2_1
		if r1_1 then
			if type(r4) ~= "table" then
				return __ordinaryBindings[3][168]
			end
			if __ordinaryBindings[2](r4.FlightStartedAt) then
				if r4.FlightStartedAt < r30.pressedAt then
					return __ordinaryBindings[3][168]
				end
				if __ordinaryBindings[2](r4.StartedAt) then
					if math.abs(r4.StartedAt - r4.FlightStartedAt) > 0.05 then
						return __ordinaryBindings[3][168]
					end
					if typeof(r4.InitialPosition) ~= "Vector3" then
						return __ordinaryBindings[3][168]
					end
					local r5 = r4.InitialPosition
					if ((r5 - r31.Position) * __ordinaryBindings[4]).Magnitude > 12 then
						return false
					end
					local r2_2 = r4.LastKickerUserId
					if r2_2 then
						r2_2 = __ordinaryBindings[5]:GetPlayerByUserId(r4.LastKickerUserId)
						local r4_1, r1_2
						if r2_2 then
							r4_1 = r2_2 ~= __ordinaryBindings[6]
							if r4_1 then
								r4_1 = r2_2.Character
								if r4_1 then
									local r4_2 = r2_2.Character:FindFirstChild(__ordinaryBindings[3][113])
									r1_2 = not r4_2
									if r4_2 then
										return ((r4_2.Position - r5) * __ordinaryBindings[4]).Magnitude > 5
									end
								else
									r1_2 = not r4_1
								end
								return r1_2
							end
						else
							r4_1 = r2_2
						end
						r1_2 = not r4_1
						return r1_2
					end
					return not r2_2
				end
				return __ordinaryBindings[3][168]
			end
			return __ordinaryBindings[3][168]
		end
		return __ordinaryBindings[3][168]
	end
	return false
end
return false
end
end
Factories.ReadPhase=function(__ordinaryBindings)
return function()
local r10 = __ordinaryBindings[1]("Client.Gameplay.Ball.Renderer")
if r10 then
	local r2, r3 = pcall(r10.GetOwnedUserId)
	if r2 then
		if r3 ~= nil then
			if r3 ~= __ordinaryBindings[2].UserId then
				local r2_1 = __ordinaryBindings[3](r3)
				if r2_1 then
					if __ordinaryBindings[4](r2_1) then
						return "carrier", r2_1
					end
					return nil
				end
			end
			return nil
		end
	end
	local r3_1, r4, r5 = pcall(r10.GetAuthoritativeMovementState)
	if r3_1 then
		if type(r4) ~= "table" then
			return nil
		end
		if r5 ~= nil then
			if r4.VolleyUserId ~= nil then
				if r4.VolleyUserId ~= __ordinaryBindings[2].UserId then
					local r3_2 = __ordinaryBindings[3](r4.VolleyUserId)
					if r3_2 then
						if __ordinaryBindings[4](r3_2) then
							return "locked", r3_2, r4, r5
						end
						return nil
					end
				end
				return nil
			end
			return __ordinaryBindings[5][175], nil, r4, r5
		end
		return nil
	end
	return nil
end
return nil
end
end
Factories.SampleFlight=function(__ordinaryBindings)
return function(r25, r26, r27, r28, r29, r30)
local r3 = r26.FlightStartedAt or r26.StartedAt
local r1 = r25.points
local part = r30 and r30.part
local goalFrame,goalSize = part and part.CFrame,part and part.Size
local unchanged = r25.state == r26 and r25.snapshot ~= nil
if unchanged then
 for key,value in r26 do
  if r25.snapshot[key] ~= value then unchanged=false;break end
 end
 if unchanged then
  for key,value in r25.snapshot do
   if r26[key] ~= value then unchanged=false;break end
  end
 end
end
if unchanged and r25.world == r27 and r25.goalPart == part
 and r25.goalFrame == goalFrame and r25.goalSize == goalSize then
 if r25.key == r3 then
  if r1 then
   if r25.from <= r28 then
    if r25.from + (#r1 - 1) * 0.02 >= r28 + r29 then
     return r25
    end
   end
  end
 end
end
local r6 = __ordinaryBindings[2][27]
r25.points = __ordinaryBindings[1]("Modules.Ball.FlightSampling").Sample(r26, r27, r28 - 0.02, (math.ceil(r29 / 0.02) + r6) * 0.02, 0.02)
local r9 = math.huge
r25.state = r26
r25.snapshot = table.clone(r26)
r25.world = r27
r25.goalPart,r25.goalFrame,r25.goalSize = part,goalFrame,goalSize
r25.key = r3
r25.from = r28
r25.crossing = r9
local r3_1 = __ordinaryBindings[1](__ordinaryBindings[2][80])
if r30 then
 if r3_1 then
  local r30_1, r31, r32 = pcall(r3_1.GetGoalCrossing, r26, r27, r30.part, r28, r29 + 0.5)
  if r30_1 then
   if __ordinaryBindings[3](r32) then
    r25.crossing = r32
    return r25
   end
  end
 end
end
return r25
end
end
Factories.VolleyThreat=function(__ordinaryBindings)
return function(r19, r20, r21)
local r2 = __ordinaryBindings[1]
local r28 = __ordinaryBindings[1]("Modules.Ball.VolleyLockOn")
local r29 = __ordinaryBindings[1]("Client.Gameplay.ActorTeams")
if r28 then
	if type(r28.Evaluate) ~= "function" then
		return nil
	end
	if r29 then
		local r30 = __ordinaryBindings[2]()
		local r5, r6, r7 = __ordinaryBindings[3]()
		local r23 = nil
		local r25 = nil
		local r24 = nil
		local r27 = nil
		local F_1 = (function(_, iterator, state, control) local resume = coroutine.wrap(function() coroutine.yield(); for key, value in iterator, state, control do coroutine.yield(true, key, value) end end); resume(); return resume end)(nil, r5, r6, r7)
		while true do
			local t114_47_1 = table.pack(F_1())
			if t114_47_1[1] then
				local r6_1 = t114_47_1[3]
				local exitTo = nil
				while true do
					if r6_1 ~= r30 then
						if __ordinaryBindings[4](r6_1) then
							local r2_1, r3 = pcall(r29.GetCharacterTeamName, r6_1)
							local r4 = pcall
							local r17 = r28.Evaluate
							if r2_1 then
								r3 = r3 or nil
							else
								r3 = nil
							end
							local r9, r10 = r4(r17, r19, r20, r6_1, r21, nil, r3)
							r9 = r9 and (type(r10) == "table" and r10.ApproachSeconds)
							if __ordinaryBindings[5](r9) then
								if r9 >= 0 then
									if r23 then
										if r9 < r23 then
											r25 = r23
											r27 = r24
											r23 = r9
											r24 = r6_1
											local t89_300_1 = table.pack(F_1())
											if t89_300_1[1] then
												r6_1 = t89_300_1[3]
												continue
											end
										elseif r25 then
											if r9 < r25 then
												r25 = r9
												r27 = r6_1
												local t79_309_1 = table.pack(F_1())
												if t79_309_1[1] then
													r6_1 = t79_309_1[3]
													continue
												end
											else
												exitTo = 1
												break
											end
										else
											r25 = r9
											r27 = r6_1
											local t71_257_1 = table.pack(F_1())
											if t71_257_1[1] then
												r6_1 = t71_257_1[3]
												continue
											end
										end
									else
										r25 = r23
										r27 = r24
										r23 = r9
										r24 = r6_1
										local t94_256_1 = table.pack(F_1())
										if t94_256_1[1] then
											r6_1 = t94_256_1[3]
											continue
										end
									end
								else
									exitTo = 1
									break
								end
							else
								exitTo = 1
								break
							end
						else
							exitTo = 1
							break
						end
						break
					else
						local t34_64_1 = table.pack(F_1())
						if t34_64_1[1] then
							r6_1 = t34_64_1[3]
							continue
						end
						break
					end
				end
				if exitTo == 1 then
					continue
				end
				break
			else
				break
			end
		end
		return r23, r24, r25, r27
	end
	return nil
end
return nil
end
end
Factories.OptimizeDirection=function(__ordinaryBindings)
return function(r33, r34, r35, r36, r37, r38, r39, r40)
local r4 = math.huge
r40 = r40 or r35
local r1, r1_1
if r33.wait then
	r1 = __ordinaryBindings[2](r33, r34.Position)
	if r1 then
		r1_1 = (r1 - r34.Position) * __ordinaryBindings[3]
		local r2 = r1_1.Magnitude
		local r5 = r2 > 0.25
		if r5 then
			if r38 then
				return __ordinaryBindings[4](r1_1.Unit, r38, r39), r4, true
			end
			return r1_1.Unit, r4, true
		end
		if r38 then
			if r33.wait then
				r35 = __ordinaryBindings[4](r35, r38, r39)
			end
		end
	elseif r38 then
		if r33.wait then
			r35 = __ordinaryBindings[4](r35, r38, r39)
		end
	end
else
	if r38 then
		r35, r4 = __ordinaryBindings[1](r33, __ordinaryBindings[1](r33, r38, r39, r36, r40, r37, r38, r39), r36 * 0.5, r36 * 0.25, r40, r37, r38, r39)
		if not (r4 < 10) then
			local r1_2 = __ordinaryBindings[2](r33, r34.Position)
			if r1_2 then
				r1_1 = (r1_2 - r34.Position) * __ordinaryBindings[3]
				if r1_1.Magnitude > 0.25 then
					return __ordinaryBindings[4](r1_1.Unit, r38, r39), r4, true
				end
				if r33.wait then
					r35 = __ordinaryBindings[4](r35, r38, r39)
				end
			elseif r33.wait then
				r35 = __ordinaryBindings[4](r35, r38, r39)
			end
			return r35, r4, r33.wait
		end
	else
		local r41_1, r42_1 = __ordinaryBindings[1](r33, __ordinaryBindings[1](r33, r35, 3.1415926535897931, r36, r40, r37), r36 * 0.5, r36 * 0.25, r40, r37, r38, r39)
		r35 = r41_1
		r4 = r42_1
		if not (r4 < 10) then
			r1 = __ordinaryBindings[2](r33, r34.Position)
			if r1 then
				r1_1 = (r1 - r34.Position) * __ordinaryBindings[3]
				if r1_1.Magnitude > 0.25 then
					if r38 then
						return __ordinaryBindings[4](r1_1.Unit, r38, r39), r4, true
					end
					return r1_1.Unit, r4, true
				end
				if r38 then
					if r33.wait then
						r35 = __ordinaryBindings[4](r35, r38, r39)
					end
				end
				return r35, r4, r33.wait
			end
			if r38 then
				if r33.wait then
					r35 = __ordinaryBindings[4](r35, r38, r39)
				end
			end
			return r35, r4, r33.wait
		end
	end
	return r35, r4, false
end
return r35, r4, r33.wait
end
end
Factories.Protect=function(__ordinaryBindings)
return function(r23, ...)
local r3 = __ordinaryBindings[1]
if __ordinaryBindings[1] then
	r3 = __ordinaryBindings[2]
	if __ordinaryBindings[2] then
		r3 = __ordinaryBindings[2]()
		if r3 then
			__ordinaryBindings[1](__ordinaryBindings[3][197])
		end
	elseif r3 then
		__ordinaryBindings[1](__ordinaryBindings[3][197])
	end
elseif r3 then
	__ordinaryBindings[1](__ordinaryBindings[3][197])
end
local r2 = table.pack
local r1 = pcall
local r24 = table.pack(...)
r24.n = 2 + r24.n - 1
table.move(r24, 1, r24.n, 2, r24)
r24[1] = r23
local r2_1 = r2(r1(table.unpack(r24, 1, r24.n)))
if r3 then
	__ordinaryBindings[1](r3)
end
return table.unpack(r2_1, __ordinaryBindings[3][27], r2_1.n)
end
end
Factories.DirectionChoiceHook=function(__ordinaryBindings)
return function(...)
local r28 = table.pack(...)
local r25 = __ordinaryBindings[1](...)
if __ordinaryBindings[2].DiveAimbot then
	if __ordinaryBindings[3].keeperDiving then
		return r25
	end
	local r23, r24 = pcall(__ordinaryBindings[4], r25, select(2, table.unpack(r28, 1, r28.n)))
	if r23 then
		if r24 then
			return r24
		end
		return r25
	end
	return r25
end
return r25
end
end
Factories.DisplayDelay=function(__ordinaryBindings)
return function(r27)
local r5 = __ordinaryBindings[1]("Modules.Characters.CharacterMotion")
local r1, r2 = pcall(r5 and r5.GetDisplayDelaySeconds, r27)
if r1 then
	local r3 = __ordinaryBindings[2][109]
	if type(r2) == r3 then
		if r2 then
			return r2
		end
	end
end
return 0
end
end
Factories.EligibleActor=function(__ordinaryBindings)
return function(r23)
local r5 = __ordinaryBindings[1](__ordinaryBindings[2][171])
local r1, r2 = pcall(r5 and r5.IsActive)
if r1 then
	if r2 then
		return true
	end
end
local r2_1 = __ordinaryBindings[1](__ordinaryBindings[2][63])
local r3_1 = __ordinaryBindings[3]()
local r21, r22 = pcall(r2_1 and r2_1.GetCharacterTeamName, r23)
local r1_2 = r3_1 ~= nil
if r1_2 then
	if r21 then
		r21 = r22 ~= nil
		if r21 then
			return r22 ~= r3_1
		end
	end
	return r21
end
return r1_2
end
end
Factories.ReadTuning=function(__ordinaryBindings)
return function()
if __ordinaryBindings[1] then
	return __ordinaryBindings[1]
end
local r1 = __ordinaryBindings[2]("Modules.Gameplay.HitboxSettings")
local r6 = __ordinaryBindings[2](__ordinaryBindings[3][60])
local r2 = __ordinaryBindings[2](__ordinaryBindings[3][180])
local r19 = __ordinaryBindings[2]("Modules.Actions.GoalkeeperDiveAssist")
local r21 = r1.AirReceive
local r23 = r1.SlideTackle
local r4 = math.max
local r1_1
if r2 then
	r1_1 = r2.BallRadius or 1
else
	r1_1 = 1
end
local r4_1 = r4(1.25, r1_1 * 2)
local r7 = math.huge
local r12 = -math.huge
local r15 = math.huge
local F_1 = (function(_, iterator, state, control) local resume = coroutine.wrap(function() coroutine.yield(); for key, value in iterator, state, control do coroutine.yield(true, key, value) end end); resume(); return resume end)(nil, r6.Parts, nil, nil)
local t240_143_1 = table.pack(F_1())
if t240_143_1[1] then
	local r2_1 = t240_143_1[3]
	local r6_1 = math.min(r7, r2_1.CFrameOffset.Y - r2_1.Size.Y * __ordinaryBindings[3][119])
	local r8 = math.max(r12, r2_1.CFrameOffset.Y + r2_1.Size.Y * __ordinaryBindings[3][119])
	local r14 = math.min(r15, r2_1.Size.X, r2_1.Size.Z)
	while true do
		r7 = r6_1
		r12 = r8
		r15 = r14
		local t104_659_1 = table.pack(F_1())
		if t104_659_1[1] then
			local r2_3 = t104_659_1[3]
			r6_1 = math.min(r7, r2_3.CFrameOffset.Y - r2_3.Size.Y * __ordinaryBindings[3][119])
			r8 = math.max(r12, r2_3.CFrameOffset.Y + r2_3.Size.Y * __ordinaryBindings[3][119])
			r14 = math.min(r15, r2_3.Size.X, r2_3.Size.Z)
		else
			break
		end
	end
end
local F_0
F_1 = F_0
local r1_3
if r19 then
	r1_3 = r19.Constants or {}
else
	r1_3 = {}
end
local r2_2 = {
	saveX = (r21.Size.X + r4_1) * 0.5,
	saveY = (r21.Size.Y + r4_1) * 0.5,
	saveZ = (r21.Size.Z + r4_1) * 0.5 + __ordinaryBindings[4].SaveReachStuds,
	saveDrop = r21.CFrameOffset.Y,
	tackleX = (r23.Size.X + r15) * __ordinaryBindings[3][119],
	tackleY = (r23.Size.Y + r12 - r7) * 0.5,
	tackleZ = (r23.Size.Z + r15) * __ordinaryBindings[3][119],
	tackleAhead = -r23.CFrameOffset.Z,
	tackleDrop = r23.CFrameOffset.Y,
	body = (r12 + r7) * __ordinaryBindings[3][119],
}
r2_2.lift = r1_3.MaximumVerticalVelocityChange or 0
r2_2.liftGravity = r1_3.LiftGravityPerStud or __ordinaryBindings[3][161]
__ordinaryBindings[1] = r2_2
return __ordinaryBindings[1]
end
end
Factories.ReadPingDelay=function(__ordinaryBindings)
return function()
local r5, r6 = pcall(__ordinaryBindings[1].GetNetworkPing, __ordinaryBindings[1])
if r5 then
	if __ordinaryBindings[2](r6) then
		return (math.clamp(r6 * 0.5 + 0.015, 0.05, __ordinaryBindings[3][77]))
	end
end
return 0.065
end
end
Factories.StopUpdater=function(__ordinaryBindings)
return function(r22)
r22.connection:Disconnect()
if __ordinaryBindings[1] ~= r22 then
	return
end
__ordinaryBindings[1] = nil
end
end
Factories.AddTrack=function(__ordinaryBindings)
return function(r27, r28, r29, r30)
local r1 = r27.count + 1
local r2 = r27.targets[r1]
if not r2 then
	r2 = { points = {} }
	r27.targets[r1] = r2
end
r2.tackle = r28
r2.weight = r29
r2.group = r30
r27.count = r1
return r2.points
end
end
Factories.PrepareDive=function(__ordinaryBindings)
return function(r37, r38, r39)
local r2 = 235260714
if type(r37) ~= "table" then
	return nil
end
local r12 = __ordinaryBindings[1]()
local r11 = __ordinaryBindings[2]()
local r3 = __ordinaryBindings[3].GetFlatUnit(r38.LookVector, r39)
if r12 then
	if r11 then
		if r3 then
			local r7 = r11.Position
			local r4, r5 = pcall(__ordinaryBindings[4]("Client.Gameplay.Ball.Renderer").GetTargetPosition, nil, r7)
			if r4 then
				if typeof(r5) ~= "Vector3" then
					return nil
				end
				local r2_1 = r2 + 207106676
				local r9 = math.cos(math.rad(__ordinaryBindings[5].DiveAimFov * 0.5))
				local r15 = (r5 - r11.Position) * __ordinaryBindings[6]
				local r10 = (r5 - r38.Position) * __ordinaryBindings[6]
				if r15.Magnitude < 0.5 then
					return nil
				end
				local r10_2, r4_35, r38_1, r3_50, r39_1
				if r15.Unit:Dot(r3) < r9 then
					if r10.Magnitude < __ordinaryBindings[7][119] then
						return nil
					end
					if r10.Unit:Dot(r3) < r9 then
						return nil
					end
					__ordinaryBindings[8]()
					bit32.band(241040254, r2_1)
					local r10_3 = __ordinaryBindings[4](__ordinaryBindings[7][84])
					local r9_2 = pcall
					if r10_3 then
						local r4_8, r5_3 = r9_2(r10_3.GetStandingY, r12:FindFirstChildOfClass("Humanoid"), r11)
						r10_2 = {
							root = r11,
							started = os.clock(),
							frameAt = os.clock(),
							pressedAt = __ordinaryBindings[9](),
							lead = __ordinaryBindings[10](),
							distance = __ordinaryBindings[11].GetDistance(r12),
						}
						local r2_9, r13_7, r16_7, r12_15, r4_25, r7_15, r11_15, r3_30, r3_110, r3_111, r3_122, r3_123, r12_16, r4_26, r7_16, r11_16, r3_32, r3_102, r3_103, r3_114, r3_115
						if r4_8 then
							r2_1 = r2_1 + 3115868160 + 1179099136
							if __ordinaryBindings[12](r5_3) then
								if r5_3 then
									r10_2.standY = r5_3
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_12 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_9 = r10_2.plan
										local r16_9 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_19 = __ordinaryBindings[15](r13_9, r11, r3, r16_9, 0.02, nil, nil, r15.Unit)
											local r4_29 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_19 = r12_19:Dot(r3)
											local r11_19 = r12_19:Dot(r4_29)
											local r3_38 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_19, r11_19)]
											if r3_38 then
												r4_35 = {
													Name = r3_38.Name,
													Forward = r7_19,
													Right = r11_19,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_38
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_126 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_126
													r3_50 = r3_126.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_127 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_127
													r3_50 = r3_127.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_19, Right = r11_19 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_136 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_136
													r3_50 = r3_136.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_137 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_137
													r3_50 = r3_137.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_20 = __ordinaryBindings[15](r13_9, r11, r3, r16_9, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_30 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_20 = r12_20:Dot(r3)
											local r11_20 = r12_20:Dot(r4_30)
											local r3_40 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_20, r11_20)]
											if r3_40 then
												r4_35 = {
													Name = r3_40.Name,
													Forward = r7_20,
													Right = r11_20,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_40
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_118 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_118
													r3_50 = r3_118.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_119 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_119
													r3_50 = r3_119.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_20, Right = r11_20 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_130 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_130
													r3_50 = r3_130.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_131 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_131
													r3_50 = r3_131.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								else
									r10_2.standY = r11.Position.Y
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_13 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_11 = r10_2.plan
										local r16_11 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_23 = __ordinaryBindings[15](r13_11, r11, r3, r16_11, 0.02, nil, nil, r15.Unit)
											local r4_33 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_23 = r12_23:Dot(r3)
											local r11_23 = r12_23:Dot(r4_33)
											local r3_46 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_23, r11_23)]
											if r3_46 then
												r4_35 = {
													Name = r3_46.Name,
													Forward = r7_23,
													Right = r11_23,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_46
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_140 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_140
													r3_50 = r3_140.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_141 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_141
													r3_50 = r3_141.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_23, Right = r11_23 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_144 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_144
													r3_50 = r3_144.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_145 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_145
													r3_50 = r3_145.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_24 = __ordinaryBindings[15](r13_11, r11, r3, r16_11, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_34 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_24 = r12_24:Dot(r3)
											local r11_24 = r12_24:Dot(r4_34)
											local r3_48 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_24, r11_24)]
											if r3_48 then
												r4_35 = {
													Name = r3_48.Name,
													Forward = r7_24,
													Right = r11_24,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_48
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_134 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_134
													r3_50 = r3_134.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_135 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_135
													r3_50 = r3_135.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_24, Right = r11_24 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_142 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_142
													r3_50 = r3_142.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_143 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_143
													r3_50 = r3_143.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								end
							else
								r10_2.standY = r11.Position.Y
								r10_2.goal = __ordinaryBindings[13](r11)
								r2_9 = r2_1 + 4026530688
								r10_2.plan = {
									trav = {},
									ys = {},
									lift = {},
									targets = {},
									held = {},
									count = __ordinaryBindings[7][161],
									n = __ordinaryBindings[7][161],
									step = 0.02,
									caps = { 3, 1.5, 1.5 },
									got = { 0, 0, __ordinaryBindings[7][161] },
								}
								r10_2.samples = {}
								r10_2.threatChecked = -math.huge
								if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
									r13_7 = r10_2.plan
									r16_7 = __ordinaryBindings[7][100]
									if r10_2.plan.carrier then
										r12_15 = __ordinaryBindings[15](r13_7, r11, r3, r16_7, 0.02, nil, nil, r15.Unit)
										r4_25 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_33 = r12_15.Dot
										r7_15 = r5_33(r12_15, r3)
										local r5_34 = r12_15.Dot
										r11_15 = r5_34(r12_15, r4_25)
										local r3_29 = __ordinaryBindings[3].GetDirectionName
										r3_30 = __ordinaryBindings[3].DirectionChoices[r3_29(r7_15, r11_15)]
										if r3_30 then
											r4_35 = { Name = r3_30.Name, Forward = r7_15, Right = r11_15 }
											r10_2.choice = r4_35
											r10_2.named = r3_30
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_110 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_110
												r3_50 = r3_110.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_111 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_111
												r3_50 = r3_111.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_15, Right = r11_15 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_122 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_122
												r3_50 = r3_122.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_123 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_123
												r3_50 = r3_123.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									else
										r12_16 = __ordinaryBindings[15](r13_7, r11, r3, r16_7, __ordinaryBindings[7][161], nil, nil, r15.Unit)
										r4_26 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_35 = r12_16.Dot
										r7_16 = r5_35(r12_16, r3)
										local r5_36 = r12_16.Dot
										r11_16 = r5_36(r12_16, r4_26)
										local r3_31 = __ordinaryBindings[3].GetDirectionName
										r3_32 = __ordinaryBindings[3].DirectionChoices[r3_31(r7_16, r11_16)]
										if r3_32 then
											r4_35 = { Name = r3_32.Name, Forward = r7_16, Right = r11_16 }
											r10_2.choice = r4_35
											r10_2.named = r3_32
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_102 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_102
												r3_50 = r3_102.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_103 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_103
												r3_50 = r3_103.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_16, Right = r11_16 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_114 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_114
												r3_50 = r3_114.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_115 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_115
												r3_50 = r3_115.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									end
									r10_2.connection = r3_50(r38_1, r39_1)
									__ordinaryBindings[16] = r10_2
									return r4_35
								end
							end
						else
							r10_2.standY = r11.Position.Y
							r10_2.goal = __ordinaryBindings[13](r11)
							r2_9 = r2_1 + 4026530688
							r10_2.plan = {
								trav = {},
								ys = {},
								lift = {},
								targets = {},
								held = {},
								count = __ordinaryBindings[7][161],
								n = __ordinaryBindings[7][161],
								step = 0.02,
								caps = { 3, 1.5, 1.5 },
								got = { 0, 0, __ordinaryBindings[7][161] },
							}
							r10_2.samples = {}
							r10_2.threatChecked = -math.huge
							if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
								r13_7 = r10_2.plan
								r16_7 = __ordinaryBindings[7][100]
								if r10_2.plan.carrier then
									r12_15 = __ordinaryBindings[15](r13_7, r11, r3, r16_7, 0.02, nil, nil, r15.Unit)
									r4_25 = Vector3.new(-r3.Z, 0, r3.X)
									r7_15 = r12_15:Dot(r3)
									r11_15 = r12_15:Dot(r4_25)
									r3_30 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_15, r11_15)]
									if r3_30 then
										r4_35 = { Name = r3_30.Name, Forward = r7_15, Right = r11_15 }
										r10_2.choice = r4_35
										r10_2.named = r3_30
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_110 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_110
											r3_50 = r3_110.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_111 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_111
											r3_50 = r3_111.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_15, Right = r11_15 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_122 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_122
											r3_50 = r3_122.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_123 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_123
											r3_50 = r3_123.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								else
									r12_16 = __ordinaryBindings[15](r13_7, r11, r3, r16_7, __ordinaryBindings[7][161], nil, nil, r15.Unit)
									r4_26 = Vector3.new(-r3.Z, 0, r3.X)
									r7_16 = r12_16:Dot(r3)
									r11_16 = r12_16:Dot(r4_26)
									r3_32 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_16, r11_16)]
									if r3_32 then
										r4_35 = { Name = r3_32.Name, Forward = r7_16, Right = r11_16 }
										r10_2.choice = r4_35
										r10_2.named = r3_32
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_102 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_102
											r3_50 = r3_102.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_103 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_103
											r3_50 = r3_103.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_16, Right = r11_16 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_114 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_114
											r3_50 = r3_114.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_115 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_115
											r3_50 = r3_115.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								end
								r10_2.connection = r3_50(r38_1, r39_1)
								__ordinaryBindings[16] = r10_2
								return r4_35
							end
						end
					else
						local r4_10, r5_4 = r9_2(r10_3, r12:FindFirstChildOfClass("Humanoid"), r11)
						r10_2 = {
							root = r11,
							started = os.clock(),
							frameAt = os.clock(),
							pressedAt = __ordinaryBindings[9](),
							lead = __ordinaryBindings[10](),
							distance = __ordinaryBindings[11].GetDistance(r12),
						}
						local r2_8, r13_6, r16_6, r12_13, r4_23, r7_13, r11_13, r3_26, r3_96, r3_97, r3_108, r3_109, r12_14, r4_24, r7_14, r11_14, r3_28, r3_88, r3_89, r3_100, r3_101
						if r4_10 then
							r2_1 = r2_1 + 3115868160 + 1179099136
							if __ordinaryBindings[12](r5_4) then
								if r5_4 then
									r10_2.standY = r5_4
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_10 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_8 = r10_2.plan
										local r16_8 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_17 = __ordinaryBindings[15](r13_8, r11, r3, r16_8, 0.02, nil, nil, r15.Unit)
											local r4_27 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_17 = r12_17:Dot(r3)
											local r11_17 = r12_17:Dot(r4_27)
											local r3_34 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_17, r11_17)]
											if r3_34 then
												r4_35 = {
													Name = r3_34.Name,
													Forward = r7_17,
													Right = r11_17,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_34
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_112 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_112
													r3_50 = r3_112.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_113 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_113
													r3_50 = r3_113.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_17, Right = r11_17 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_124 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_124
													r3_50 = r3_124.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_125 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_125
													r3_50 = r3_125.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_18 = __ordinaryBindings[15](r13_8, r11, r3, r16_8, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_28 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_18 = r12_18:Dot(r3)
											local r11_18 = r12_18:Dot(r4_28)
											local r3_36 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_18, r11_18)]
											if r3_36 then
												r4_35 = {
													Name = r3_36.Name,
													Forward = r7_18,
													Right = r11_18,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_36
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_104 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_104
													r3_50 = r3_104.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_105 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_105
													r3_50 = r3_105.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_18, Right = r11_18 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_116 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_116
													r3_50 = r3_116.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_117 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_117
													r3_50 = r3_117.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								else
									r10_2.standY = r11.Position.Y
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_11 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_10 = r10_2.plan
										local r16_10 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_21 = __ordinaryBindings[15](r13_10, r11, r3, r16_10, 0.02, nil, nil, r15.Unit)
											local r4_31 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_21 = r12_21:Dot(r3)
											local r11_21 = r12_21:Dot(r4_31)
											local r3_42 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_21, r11_21)]
											if r3_42 then
												r4_35 = {
													Name = r3_42.Name,
													Forward = r7_21,
													Right = r11_21,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_42
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_128 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_128
													r3_50 = r3_128.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_129 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_129
													r3_50 = r3_129.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_21, Right = r11_21 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_138 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_138
													r3_50 = r3_138.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_139 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_139
													r3_50 = r3_139.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_22 = __ordinaryBindings[15](r13_10, r11, r3, r16_10, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_32 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_22 = r12_22:Dot(r3)
											local r11_22 = r12_22:Dot(r4_32)
											local r3_44 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_22, r11_22)]
											if r3_44 then
												r4_35 = {
													Name = r3_44.Name,
													Forward = r7_22,
													Right = r11_22,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_44
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_120 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_120
													r3_50 = r3_120.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_121 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_121
													r3_50 = r3_121.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_22, Right = r11_22 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_132 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_132
													r3_50 = r3_132.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_133 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_133
													r3_50 = r3_133.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								end
							else
								r10_2.standY = r11.Position.Y
								r10_2.goal = __ordinaryBindings[13](r11)
								r2_8 = r2_1 + 4026530688
								r10_2.plan = {
									trav = {},
									ys = {},
									lift = {},
									targets = {},
									held = {},
									count = __ordinaryBindings[7][161],
									n = __ordinaryBindings[7][161],
									step = 0.02,
									caps = { 3, 1.5, 1.5 },
									got = { 0, 0, __ordinaryBindings[7][161] },
								}
								r10_2.samples = {}
								r10_2.threatChecked = -math.huge
								if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
									r13_6 = r10_2.plan
									r16_6 = __ordinaryBindings[7][100]
									if r10_2.plan.carrier then
										r12_13 = __ordinaryBindings[15](r13_6, r11, r3, r16_6, 0.02, nil, nil, r15.Unit)
										r4_23 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_29 = r12_13.Dot
										r7_13 = r5_29(r12_13, r3)
										local r5_30 = r12_13.Dot
										r11_13 = r5_30(r12_13, r4_23)
										local r3_25 = __ordinaryBindings[3].GetDirectionName
										r3_26 = __ordinaryBindings[3].DirectionChoices[r3_25(r7_13, r11_13)]
										if r3_26 then
											r4_35 = { Name = r3_26.Name, Forward = r7_13, Right = r11_13 }
											r10_2.choice = r4_35
											r10_2.named = r3_26
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_96 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_96
												r3_50 = r3_96.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_97 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_97
												r3_50 = r3_97.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_13, Right = r11_13 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_108 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_108
												r3_50 = r3_108.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_109 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_109
												r3_50 = r3_109.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									else
										r12_14 = __ordinaryBindings[15](r13_6, r11, r3, r16_6, __ordinaryBindings[7][161], nil, nil, r15.Unit)
										r4_24 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_31 = r12_14.Dot
										r7_14 = r5_31(r12_14, r3)
										local r5_32 = r12_14.Dot
										r11_14 = r5_32(r12_14, r4_24)
										local r3_27 = __ordinaryBindings[3].GetDirectionName
										r3_28 = __ordinaryBindings[3].DirectionChoices[r3_27(r7_14, r11_14)]
										if r3_28 then
											r4_35 = { Name = r3_28.Name, Forward = r7_14, Right = r11_14 }
											r10_2.choice = r4_35
											r10_2.named = r3_28
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_88 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_88
												r3_50 = r3_88.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_89 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_89
												r3_50 = r3_89.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_14, Right = r11_14 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_100 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_100
												r3_50 = r3_100.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_101 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_101
												r3_50 = r3_101.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									end
									r10_2.connection = r3_50(r38_1, r39_1)
									__ordinaryBindings[16] = r10_2
									return r4_35
								end
							end
						else
							r10_2.standY = r11.Position.Y
							r10_2.goal = __ordinaryBindings[13](r11)
							r2_8 = r2_1 + 4026530688
							r10_2.plan = {
								trav = {},
								ys = {},
								lift = {},
								targets = {},
								held = {},
								count = __ordinaryBindings[7][161],
								n = __ordinaryBindings[7][161],
								step = 0.02,
								caps = { 3, 1.5, 1.5 },
								got = { 0, 0, __ordinaryBindings[7][161] },
							}
							r10_2.samples = {}
							r10_2.threatChecked = -math.huge
							if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
								r13_6 = r10_2.plan
								r16_6 = __ordinaryBindings[7][100]
								if r10_2.plan.carrier then
									r12_13 = __ordinaryBindings[15](r13_6, r11, r3, r16_6, 0.02, nil, nil, r15.Unit)
									r4_23 = Vector3.new(-r3.Z, 0, r3.X)
									r7_13 = r12_13:Dot(r3)
									r11_13 = r12_13:Dot(r4_23)
									r3_26 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_13, r11_13)]
									if r3_26 then
										r4_35 = { Name = r3_26.Name, Forward = r7_13, Right = r11_13 }
										r10_2.choice = r4_35
										r10_2.named = r3_26
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_96 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_96
											r3_50 = r3_96.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_97 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_97
											r3_50 = r3_97.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_13, Right = r11_13 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_108 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_108
											r3_50 = r3_108.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_109 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_109
											r3_50 = r3_109.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								else
									r12_14 = __ordinaryBindings[15](r13_6, r11, r3, r16_6, __ordinaryBindings[7][161], nil, nil, r15.Unit)
									r4_24 = Vector3.new(-r3.Z, 0, r3.X)
									r7_14 = r12_14:Dot(r3)
									r11_14 = r12_14:Dot(r4_24)
									r3_28 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_14, r11_14)]
									if r3_28 then
										r4_35 = { Name = r3_28.Name, Forward = r7_14, Right = r11_14 }
										r10_2.choice = r4_35
										r10_2.named = r3_28
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_88 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_88
											r3_50 = r3_88.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_89 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_89
											r3_50 = r3_89.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_14, Right = r11_14 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_100 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_100
											r3_50 = r3_100.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_101 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_101
											r3_50 = r3_101.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								end
								r10_2.connection = r3_50(r38_1, r39_1)
								__ordinaryBindings[16] = r10_2
								return r4_35
							end
						end
					end
				else
					__ordinaryBindings[8]()
					bit32.band(241040254, r2_1)
					local r10_1 = __ordinaryBindings[4](__ordinaryBindings[7][84])
					local r9_1 = pcall
					if r10_1 then
						local r4_4, r5_1 = r9_1(r10_1.GetStandingY, r12:FindFirstChildOfClass("Humanoid"), r11)
						r10_2 = {
							root = r11,
							started = os.clock(),
							frameAt = os.clock(),
							pressedAt = __ordinaryBindings[9](),
							lead = __ordinaryBindings[10](),
							distance = __ordinaryBindings[11].GetDistance(r12),
						}
						local r2_3, r13_1, r16_1, r12_3, r4_13, r7_3, r11_3, r3_6, r3_62, r3_63, r3_74, r3_75, r12_4, r4_14, r7_4, r11_4, r3_8, r3_56, r3_57, r3_66, r3_67
						if r4_4 then
							r2_1 = r2_1 + 3115868160 + 1179099136
							if __ordinaryBindings[12](r5_1) then
								if r5_1 then
									r10_2.standY = r5_1
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_6 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_3 = r10_2.plan
										local r16_3 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_7 = __ordinaryBindings[15](r13_3, r11, r3, r16_3, 0.02, nil, nil, r15.Unit)
											local r4_17 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_7 = r12_7:Dot(r3)
											local r11_7 = r12_7:Dot(r4_17)
											local r3_14 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_7, r11_7)]
											if r3_14 then
												r4_35 = { Name = r3_14.Name, Forward = r7_7, Right = r11_7 }
												r10_2.choice = r4_35
												r10_2.named = r3_14
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_78 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_78
													r3_50 = r3_78.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_79 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_79
													r3_50 = r3_79.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_7, Right = r11_7 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_90 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_90
													r3_50 = r3_90.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_91 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_91
													r3_50 = r3_91.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_8 = __ordinaryBindings[15](r13_3, r11, r3, r16_3, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_18 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_8 = r12_8:Dot(r3)
											local r11_8 = r12_8:Dot(r4_18)
											local r3_16 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_8, r11_8)]
											if r3_16 then
												r4_35 = { Name = r3_16.Name, Forward = r7_8, Right = r11_8 }
												r10_2.choice = r4_35
												r10_2.named = r3_16
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_70 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_70
													r3_50 = r3_70.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_71 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_71
													r3_50 = r3_71.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_8, Right = r11_8 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_82 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_82
													r3_50 = r3_82.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_83 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_83
													r3_50 = r3_83.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								else
									r10_2.standY = r11.Position.Y
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_7 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_5 = r10_2.plan
										local r16_5 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_11 = __ordinaryBindings[15](r13_5, r11, r3, r16_5, 0.02, nil, nil, r15.Unit)
											local r4_21 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_11 = r12_11:Dot(r3)
											local r11_11 = r12_11:Dot(r4_21)
											local r3_22 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_11, r11_11)]
											if r3_22 then
												r4_35 = {
													Name = r3_22.Name,
													Forward = r7_11,
													Right = r11_11,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_22
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_94 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_94
													r3_50 = r3_94.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_95 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_95
													r3_50 = r3_95.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_11, Right = r11_11 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_106 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_106
													r3_50 = r3_106.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_107 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_107
													r3_50 = r3_107.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_12 = __ordinaryBindings[15](r13_5, r11, r3, r16_5, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_22 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_12 = r12_12:Dot(r3)
											local r11_12 = r12_12:Dot(r4_22)
											local r3_24 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_12, r11_12)]
											if r3_24 then
												r4_35 = {
													Name = r3_24.Name,
													Forward = r7_12,
													Right = r11_12,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_24
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_86 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_86
													r3_50 = r3_86.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_87 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_87
													r3_50 = r3_87.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_12, Right = r11_12 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_98 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_98
													r3_50 = r3_98.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_99 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_99
													r3_50 = r3_99.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								end
							else
								r10_2.standY = r11.Position.Y
								r10_2.goal = __ordinaryBindings[13](r11)
								r2_3 = r2_1 + 4026530688
								r10_2.plan = {
									trav = {},
									ys = {},
									lift = {},
									targets = {},
									held = {},
									count = __ordinaryBindings[7][161],
									n = __ordinaryBindings[7][161],
									step = 0.02,
									caps = { 3, 1.5, 1.5 },
									got = { 0, 0, __ordinaryBindings[7][161] },
								}
								r10_2.samples = {}
								r10_2.threatChecked = -math.huge
								if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
									r13_1 = r10_2.plan
									r16_1 = __ordinaryBindings[7][100]
									if r10_2.plan.carrier then
										r12_3 = __ordinaryBindings[15](r13_1, r11, r3, r16_1, 0.02, nil, nil, r15.Unit)
										r4_13 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_9 = r12_3.Dot
										r7_3 = r5_9(r12_3, r3)
										local r5_10 = r12_3.Dot
										r11_3 = r5_10(r12_3, r4_13)
										local r3_5 = __ordinaryBindings[3].GetDirectionName
										r3_6 = __ordinaryBindings[3].DirectionChoices[r3_5(r7_3, r11_3)]
										if r3_6 then
											r4_35 = { Name = r3_6.Name, Forward = r7_3, Right = r11_3 }
											r10_2.choice = r4_35
											r10_2.named = r3_6
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_62 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_62
												r3_50 = r3_62.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_63 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_63
												r3_50 = r3_63.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_3, Right = r11_3 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_74 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_74
												r3_50 = r3_74.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_75 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_75
												r3_50 = r3_75.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									else
										r12_4 = __ordinaryBindings[15](r13_1, r11, r3, r16_1, __ordinaryBindings[7][161], nil, nil, r15.Unit)
										r4_14 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_11 = r12_4.Dot
										r7_4 = r5_11(r12_4, r3)
										local r5_12 = r12_4.Dot
										r11_4 = r5_12(r12_4, r4_14)
										local r3_7 = __ordinaryBindings[3].GetDirectionName
										r3_8 = __ordinaryBindings[3].DirectionChoices[r3_7(r7_4, r11_4)]
										if r3_8 then
											r4_35 = { Name = r3_8.Name, Forward = r7_4, Right = r11_4 }
											r10_2.choice = r4_35
											r10_2.named = r3_8
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_56 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_56
												r3_50 = r3_56.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_57 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_57
												r3_50 = r3_57.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_4, Right = r11_4 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_66 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_66
												r3_50 = r3_66.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_67 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_67
												r3_50 = r3_67.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									end
									r10_2.connection = r3_50(r38_1, r39_1)
									__ordinaryBindings[16] = r10_2
									return r4_35
								end
							end
						else
							r10_2.standY = r11.Position.Y
							r10_2.goal = __ordinaryBindings[13](r11)
							r2_3 = r2_1 + 4026530688
							r10_2.plan = {
								trav = {},
								ys = {},
								lift = {},
								targets = {},
								held = {},
								count = __ordinaryBindings[7][161],
								n = __ordinaryBindings[7][161],
								step = 0.02,
								caps = { 3, 1.5, 1.5 },
								got = { 0, 0, __ordinaryBindings[7][161] },
							}
							r10_2.samples = {}
							r10_2.threatChecked = -math.huge
							if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
								r13_1 = r10_2.plan
								r16_1 = __ordinaryBindings[7][100]
								if r10_2.plan.carrier then
									r12_3 = __ordinaryBindings[15](r13_1, r11, r3, r16_1, 0.02, nil, nil, r15.Unit)
									r4_13 = Vector3.new(-r3.Z, 0, r3.X)
									r7_3 = r12_3:Dot(r3)
									r11_3 = r12_3:Dot(r4_13)
									r3_6 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_3, r11_3)]
									if r3_6 then
										r4_35 = { Name = r3_6.Name, Forward = r7_3, Right = r11_3 }
										r10_2.choice = r4_35
										r10_2.named = r3_6
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_62 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_62
											r3_50 = r3_62.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_63 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_63
											r3_50 = r3_63.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_3, Right = r11_3 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_74 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_74
											r3_50 = r3_74.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_75 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_75
											r3_50 = r3_75.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								else
									r12_4 = __ordinaryBindings[15](r13_1, r11, r3, r16_1, __ordinaryBindings[7][161], nil, nil, r15.Unit)
									r4_14 = Vector3.new(-r3.Z, 0, r3.X)
									r7_4 = r12_4:Dot(r3)
									r11_4 = r12_4:Dot(r4_14)
									r3_8 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_4, r11_4)]
									if r3_8 then
										r4_35 = { Name = r3_8.Name, Forward = r7_4, Right = r11_4 }
										r10_2.choice = r4_35
										r10_2.named = r3_8
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_56 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_56
											r3_50 = r3_56.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_57 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_57
											r3_50 = r3_57.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_4, Right = r11_4 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_66 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_66
											r3_50 = r3_66.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_67 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_67
											r3_50 = r3_67.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								end
								r10_2.connection = r3_50(r38_1, r39_1)
								__ordinaryBindings[16] = r10_2
								return r4_35
							end
						end
					else
						local r4_6, r5_2 = r9_1(r10_1, r12:FindFirstChildOfClass("Humanoid"), r11)
						r10_2 = {
							root = r11,
							started = os.clock(),
							frameAt = os.clock(),
							pressedAt = __ordinaryBindings[9](),
							lead = __ordinaryBindings[10](),
							distance = __ordinaryBindings[11].GetDistance(r12),
						}
						local r2_2, r13, r16, r12_1, r4_11, r7_1, r11_1, r3_2, r3_52, r3_53, r3_60, r3_61, r12_2, r4_12, r7_2, r11_2, r3_4, r3_49, r3_51, r3_54, r3_55
						if r4_6 then
							r2_1 = r2_1 + 3115868160 + 1179099136
							if __ordinaryBindings[12](r5_2) then
								if r5_2 then
									r10_2.standY = r5_2
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_4 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_2 = r10_2.plan
										local r16_2 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_5 = __ordinaryBindings[15](r13_2, r11, r3, r16_2, 0.02, nil, nil, r15.Unit)
											local r4_15 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_5 = r12_5:Dot(r3)
											local r11_5 = r12_5:Dot(r4_15)
											local r3_10 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_5, r11_5)]
											if r3_10 then
												r4_35 = { Name = r3_10.Name, Forward = r7_5, Right = r11_5 }
												r10_2.choice = r4_35
												r10_2.named = r3_10
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_64 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_64
													r3_50 = r3_64.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_65 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_65
													r3_50 = r3_65.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_5, Right = r11_5 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_76 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_76
													r3_50 = r3_76.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_77 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_77
													r3_50 = r3_77.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_6 = __ordinaryBindings[15](r13_2, r11, r3, r16_2, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_16 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_6 = r12_6:Dot(r3)
											local r11_6 = r12_6:Dot(r4_16)
											local r3_12 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_6, r11_6)]
											if r3_12 then
												r4_35 = { Name = r3_12.Name, Forward = r7_6, Right = r11_6 }
												r10_2.choice = r4_35
												r10_2.named = r3_12
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_58 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_58
													r3_50 = r3_58.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_59 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_59
													r3_50 = r3_59.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_6, Right = r11_6 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_68 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_68
													r3_50 = r3_68.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_69 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_69
													r3_50 = r3_69.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								else
									r10_2.standY = r11.Position.Y
									r10_2.goal = __ordinaryBindings[13](r11)
									local r2_5 = r2_1 + 4026530688
									r10_2.plan = {
										trav = {},
										ys = {},
										lift = {},
										targets = {},
										held = {},
										count = __ordinaryBindings[7][161],
										n = __ordinaryBindings[7][161],
										step = 0.02,
										caps = { 3, 1.5, 1.5 },
										got = { 0, 0, __ordinaryBindings[7][161] },
									}
									r10_2.samples = {}
									r10_2.threatChecked = -math.huge
									if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
										local r13_4 = r10_2.plan
										local r16_4 = __ordinaryBindings[7][100]
										if r10_2.plan.carrier then
											local r12_9 = __ordinaryBindings[15](r13_4, r11, r3, r16_4, 0.02, nil, nil, r15.Unit)
											local r4_19 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_9 = r12_9:Dot(r3)
											local r11_9 = r12_9:Dot(r4_19)
											local r3_18 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_9, r11_9)]
											if r3_18 then
												r4_35 = { Name = r3_18.Name, Forward = r7_9, Right = r11_9 }
												r10_2.choice = r4_35
												r10_2.named = r3_18
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_80 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_80
													r3_50 = r3_80.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_81 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_81
													r3_50 = r3_81.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_9, Right = r11_9 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_92 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_92
													r3_50 = r3_92.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_93 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_93
													r3_50 = r3_93.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										else
											local r12_10 = __ordinaryBindings[15](r13_4, r11, r3, r16_4, __ordinaryBindings[7][161], nil, nil, r15.Unit)
											local r4_20 = Vector3.new(-r3.Z, 0, r3.X)
											local r7_10 = r12_10:Dot(r3)
											local r11_10 = r12_10:Dot(r4_20)
											local r3_20 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_10, r11_10)]
											if r3_20 then
												r4_35 = {
													Name = r3_20.Name,
													Forward = r7_10,
													Right = r11_10,
												}
												r10_2.choice = r4_35
												r10_2.named = r3_20
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_72 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_72
													r3_50 = r3_72.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_73 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_73
													r3_50 = r3_73.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											else
												r4_35 = { Name = r37.Name, Forward = r7_10, Right = r11_10 }
												r10_2.choice = r4_35
												r10_2.named = r37
												if __ordinaryBindings[16] then
													__ordinaryBindings[17](__ordinaryBindings[16])
													local r3_84 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_84
													r3_50 = r3_84.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												else
													local r3_85 = __ordinaryBindings[18].Heartbeat
													r38_1 = r3_85
													r3_50 = r3_85.Connect
													r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
												end
											end
										end
										r10_2.connection = r3_50(r38_1, r39_1)
										__ordinaryBindings[16] = r10_2
										return r4_35
									end
								end
							else
								r10_2.standY = r11.Position.Y
								r10_2.goal = __ordinaryBindings[13](r11)
								r2_2 = r2_1 + 4026530688
								r10_2.plan = {
									trav = {},
									ys = {},
									lift = {},
									targets = {},
									held = {},
									count = __ordinaryBindings[7][161],
									n = __ordinaryBindings[7][161],
									step = 0.02,
									caps = { 3, 1.5, 1.5 },
									got = { 0, 0, __ordinaryBindings[7][161] },
								}
								r10_2.samples = {}
								r10_2.threatChecked = -math.huge
								if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
									r13 = r10_2.plan
									r16 = __ordinaryBindings[7][100]
									if r10_2.plan.carrier then
										r12_1 = __ordinaryBindings[15](r13, r11, r3, r16, 0.02, nil, nil, r15.Unit)
										r4_11 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_5 = r12_1.Dot
										r7_1 = r5_5(r12_1, r3)
										local r5_6 = r12_1.Dot
										r11_1 = r5_6(r12_1, r4_11)
										local r3_1 = __ordinaryBindings[3].GetDirectionName
										r3_2 = __ordinaryBindings[3].DirectionChoices[r3_1(r7_1, r11_1)]
										if r3_2 then
											r4_35 = { Name = r3_2.Name, Forward = r7_1, Right = r11_1 }
											r10_2.choice = r4_35
											r10_2.named = r3_2
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_52 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_52
												r3_50 = r3_52.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_53 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_53
												r3_50 = r3_53.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_1, Right = r11_1 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_60 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_60
												r3_50 = r3_60.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_61 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_61
												r3_50 = r3_61.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									else
										r12_2 = __ordinaryBindings[15](r13, r11, r3, r16, __ordinaryBindings[7][161], nil, nil, r15.Unit)
										r4_12 = Vector3.new(-r3.Z, 0, r3.X)
										local r5_7 = r12_2.Dot
										r7_2 = r5_7(r12_2, r3)
										local r5_8 = r12_2.Dot
										r11_2 = r5_8(r12_2, r4_12)
										local r3_3 = __ordinaryBindings[3].GetDirectionName
										r3_4 = __ordinaryBindings[3].DirectionChoices[r3_3(r7_2, r11_2)]
										if r3_4 then
											r4_35 = { Name = r3_4.Name, Forward = r7_2, Right = r11_2 }
											r10_2.choice = r4_35
											r10_2.named = r3_4
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_49 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_49
												r3_50 = r3_49.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_51 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_51
												r3_50 = r3_51.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										else
											r4_35 = { Name = r37.Name, Forward = r7_2, Right = r11_2 }
											r10_2.choice = r4_35
											r10_2.named = r37
											if __ordinaryBindings[16] then
												__ordinaryBindings[17](__ordinaryBindings[16])
												r3_54 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_54
												r3_50 = r3_54.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											else
												r3_55 = __ordinaryBindings[18].Heartbeat
												r38_1 = r3_55
												r3_50 = r3_55.Connect
												r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
											end
										end
									end
									r10_2.connection = r3_50(r38_1, r39_1)
									__ordinaryBindings[16] = r10_2
									return r4_35
								end
							end
						else
							r10_2.standY = r11.Position.Y
							r10_2.goal = __ordinaryBindings[13](r11)
							r2_2 = r2_1 + 4026530688
							r10_2.plan = {
								trav = {},
								ys = {},
								lift = {},
								targets = {},
								held = {},
								count = __ordinaryBindings[7][161],
								n = __ordinaryBindings[7][161],
								step = 0.02,
								caps = { 3, 1.5, 1.5 },
								got = { 0, 0, __ordinaryBindings[7][161] },
							}
							r10_2.samples = {}
							r10_2.threatChecked = -math.huge
							if __ordinaryBindings[14](r10_2, r11, nil, __ordinaryBindings[9](), 0.02) then
								r13 = r10_2.plan
								r16 = __ordinaryBindings[7][100]
								if r10_2.plan.carrier then
									r12_1 = __ordinaryBindings[15](r13, r11, r3, r16, 0.02, nil, nil, r15.Unit)
									r4_11 = Vector3.new(-r3.Z, 0, r3.X)
									r7_1 = r12_1:Dot(r3)
									r11_1 = r12_1:Dot(r4_11)
									r3_2 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_1, r11_1)]
									if r3_2 then
										r4_35 = { Name = r3_2.Name, Forward = r7_1, Right = r11_1 }
										r10_2.choice = r4_35
										r10_2.named = r3_2
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_52 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_52
											r3_50 = r3_52.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_53 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_53
											r3_50 = r3_53.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_1, Right = r11_1 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_60 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_60
											r3_50 = r3_60.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_61 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_61
											r3_50 = r3_61.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								else
									r12_2 = __ordinaryBindings[15](r13, r11, r3, r16, __ordinaryBindings[7][161], nil, nil, r15.Unit)
									r4_12 = Vector3.new(-r3.Z, 0, r3.X)
									r7_2 = r12_2:Dot(r3)
									r11_2 = r12_2:Dot(r4_12)
									r3_4 = __ordinaryBindings[3].DirectionChoices[__ordinaryBindings[3].GetDirectionName(r7_2, r11_2)]
									if r3_4 then
										r4_35 = { Name = r3_4.Name, Forward = r7_2, Right = r11_2 }
										r10_2.choice = r4_35
										r10_2.named = r3_4
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_49 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_49
											r3_50 = r3_49.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_51 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_51
											r3_50 = r3_51.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									else
										r4_35 = { Name = r37.Name, Forward = r7_2, Right = r11_2 }
										r10_2.choice = r4_35
										r10_2.named = r37
										if __ordinaryBindings[16] then
											__ordinaryBindings[17](__ordinaryBindings[16])
											r3_54 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_54
											r3_50 = r3_54.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										else
											r3_55 = __ordinaryBindings[18].Heartbeat
											r38_1 = r3_55
											r3_50 = r3_55.Connect
											r39_1 = function()local i,x=pcall( __ordinaryBindings[19] , r10_2 );if i then if not(x)then  __ordinaryBindings[17] ( r10_2 );end;else  __ordinaryBindings[17] ( r10_2 );end;end
										end
									end
								end
								r10_2.connection = r3_50(r38_1, r39_1)
								__ordinaryBindings[16] = r10_2
								return r4_35
							end
						end
					end
				end
				return nil
			end
			return nil
		end
		return nil
	end
	return nil
end
return nil
end
end
Factories.GoalFrame=function(__ordinaryBindings)
return function(arg1)
local state = 1
local r22, r4, r3, r4_1, r3_1, r8, r3_2, r2_3, r1_4, r6_2, r7_2, r7_3, r2_2, r1_3, r6, r7, r7_1, r2_5, r1_10, r6_4, r7_5, r3_4, r1_6, r1_7
while true do
	if state == 1 then
		r22 = arg1
		r4 = __ordinaryBindings[1]("Client.Gameplay.PracticeSession")
		r3 = pcall
		if r4 then
			state = 2
		else
			state = 3
		end
	elseif state == 2 then
		r4 = r4.GetDefendedGoalPart
		state = 3
	elseif state == 3 then
		local r1, r2 = r3(r4)
		r4_1 = r2
		if r1 then
			state = 4
		else
			state = 6
		end
	elseif state == 4 then
		r3_1 = nil
		if typeof(r4_1) ~= "Instance" then
			state = 6
		else
			state = 5
		end
	elseif state == 5 then
		state = 43
	elseif state == 6 then
		r8 = __ordinaryBindings[2]()
		r3_2 = __ordinaryBindings[3]:FindFirstChild("Map")
		if r3_2 then
			state = 10
		else
			state = 7
		end
	elseif state == 7 then
		if r8 then
			state = 9
		else
			state = 8
		end
	elseif state == 8 then
		r4_1 = r8
		state = 21
	elseif state == 9 then
		state = 20
	elseif state == 10 then
		r3_2 = r3_2:FindFirstChild(__ordinaryBindings[4][59])
		if r8 then
			state = 19
		else
			state = 11
		end
	elseif state == 11 then
		r4_1 = r8
		r2_3 = __ordinaryBindings[1]("Modules.Gameplay.MatchSettings")
		r1_4 = pcall
		if r2_3 then
			state = 13
		else
			state = 12
		end
	elseif state == 12 then
		r6_2 = r1_4
		r7_2 = r2_3
		state = 14
	elseif state == 13 then
		r6_2 = r1_4
		r7_2 = r2_3.GetOpposingTeamName
		state = 14
	else
		local r6_1
		if state == 14 then
			r6_1, r7_3 = r6_2(r7_2, r8)
			if r6_1 then
				state = 15
			else
				state = 34
			end
		else
			local r1_8
			if state == 15 then
				r1_8 = type(r7_3) == "string"
				if r1_8 then
					state = 16
				else
					state = 36
				end
			elseif state == 16 then
				if r3_2 then
					state = 18
				else
					state = 17
				end
			elseif state == 17 then
				state = 27
			elseif state == 18 then
				state = 38
			elseif state == 19 then
				if r3_2 then
					state = 28
				else
					state = 20
				end
			elseif state == 20 then
				r4_1 = r3_2
				state = 21
			elseif state == 21 then
				r2_2 = __ordinaryBindings[1]("Modules.Gameplay.MatchSettings")
				r1_3 = pcall
				if r2_2 then
					state = 23
				else
					state = 22
				end
			elseif state == 22 then
				r6 = r1_3
				r7 = r2_2
				state = 24
			elseif state == 23 then
				r6 = r1_3
				r7 = r2_2.GetOpposingTeamName
				state = 24
			elseif state == 24 then
				r6_1, r7_1 = r6(r7, r8)
				if r6_1 then
					state = 25
				else
					state = 34
				end
			elseif state == 25 then
				r1_8 = type(r7_1) == "string"
				if r1_8 then
					state = 26
				else
					state = 36
				end
			elseif state == 26 then
				state = 27
			elseif state == 27 then
				state = 40
			elseif state == 28 then
				r4_1 = r3_2:FindFirstChild(r8)
				if r4_1 then
					state = 29
				else
					state = 30
				end
			elseif state == 29 then
				r4_1 = r4_1:FindFirstChild("Goal")
				state = 30
			elseif state == 30 then
				r2_5 = __ordinaryBindings[1]("Modules.Gameplay.MatchSettings")
				r1_10 = pcall
				if r2_5 then
					state = 32
				else
					state = 31
				end
			elseif state == 31 then
				r6_4 = r1_10
				r7_5 = r2_5
				state = 33
			elseif state == 32 then
				r6_4 = r1_10
				r7_5 = r2_5.GetOpposingTeamName
				state = 33
			elseif state == 33 then
				r6_1, r7_3 = r6_4(r7_5, r8)
				if r6_1 then
					state = 35
				else
					state = 34
				end
			elseif state == 34 then
				state = 40
			elseif state == 35 then
				r1_8 = type(r7_3) == "string"
				if r1_8 then
					state = 37
				else
					state = 36
				end
			elseif state == 36 then
				state = 40
			elseif state == 37 then
				state = 38
			elseif state == 38 then
				r3_4 = r3_2:FindFirstChild(r7_3)
				if r3_4 then
					state = 42
				else
					state = 39
				end
			elseif state == 39 then
				state = 40
			elseif state == 40 then
				local r2_4 = __ordinaryBindings[4][66]
				if typeof(r4_1) ~= r2_4 then
					state = 56
				else
					state = 41
				end
			elseif state == 41 then
				if r4_1:IsA("BasePart") then
					state = 51
				else
					state = 45
				end
			elseif state == 42 then
				r3_1 = r3_4:FindFirstChild("Goal")
				state = 43
			elseif state == 43 then
				local r2_1 = __ordinaryBindings[4][66]
				if typeof(r4_1) ~= r2_1 then
					state = 56
				else
					state = 44
				end
			elseif state == 44 then
				if r4_1:IsA("BasePart") then
					state = 46
				else
					state = 45
				end
			elseif state == 45 then
				return nil
			elseif state == 46 then
				if r3_1 then
					state = 47
				else
					state = 51
				end
			elseif state == 47 then
				if r3_1:IsA("BasePart") then
					state = 49
				else
					state = 48
				end
			elseif state == 48 then
				state = 51
			elseif state == 49 then
				r1_6 = r3_1.Position
				if r1_6 then
					state = 52
				else
					state = 50
				end
			elseif state == 50 then
				state = 51
			elseif state == 51 then
				r1_6 = r22.Position
				state = 53
			elseif state == 52 then
				state = 53
			elseif state == 53 then
				r1_7 = (r1_6 - r4_1.Position) * __ordinaryBindings[5]
				if r1_7.Magnitude < __ordinaryBindings[4][74] then
					state = 55
				else
					state = 54
				end
			elseif state == 54 then
				local r3_3 = r1_7.Unit
				local r1_11 = Vector3.new(-r3_3.Z, 0, r3_3.X)
				local r5 = r4_1.CFrame
				local r6_3 = r4_1.Size
				local r7_4 = 2823027
				local r2_6 = function(s25, s26)
					local s2 = r5.RightVector
					local s4 = r6_3.X
					local s4_1 = math.abs(s2:Dot(s25)) * s4
					bit32.bxor(s26, 440701954)
					local s2_1 = r5.UpVector
					local s5 = r6_3.Y
					local s4_2 = s4_1 + math.abs(s2_1:Dot(s25)) * s5
					local s2_2 = r5.LookVector
					local s5_1 = r6_3.Z
					return (s4_2 + math.abs(s2_2:Dot(s25)) * s5_1) * 0.5
				end
				local r8_1 = { part = r4_1 }
				local r4_2 = r4_1.Position
				r7_4 = bit32.bxor(r7_4, 104129365)
				r8_1.mouth = r4_2 + r3_3 * r2_6(r3_3, 94460711)
				r8_1.side = r1_11 * r2_6(r1_11, 94460711)
				return r8_1
			elseif state == 55 then
				return nil
			elseif state == 56 then
				return nil
			end
		end
	end
end
end
end
return Factories

end)()
local Native={}
Native[2]=(function()
-- Extracted original native helper 2; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1)
        local l=upvalue1("Modules.Characters.Actors");
        if l then 
            if type(arg1)~="number"then 
                return nil;end;
        else 
            return nil;end;
        local T,w=pcall(l.GetByUserId,arg1);
        if T then 
            if w==nil then 
                return nil;end;
        else 
            return nil;end;
        T,arg1=pcall(l.GetCharacter,w);
        return T and typeof(arg1)=="Instance"and arg1 or nil;
    end;
end

end)()
Native[11]=(function()
-- Extracted original native helper 11; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1)
        local l=upvalue1("Modules.Characters.CharacterMotion");
        if l then 
            local T,w=pcall(l.GetVelocity,arg1);
            if T then 
                if typeof(w)=="Vector3"then 
                    return w;end;end;end;
        l=arg1:FindFirstChild("HumanoidRootPart");
        return l and l.AssemblyLinearVelocity or Vector3.zero;
    end;
end

end)()
Native[26]=(function()
-- Extracted original native helper 26; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function()
        local i=upvalue1();
        if not(i)then 
            return nil;end;
        local T=upvalue2("Client.Gameplay.ActorTeams");
        if not(T)then 
            return nil;end;
        local l,w=pcall(T.GetCharacterTeamName,i);
        return l and w or nil;
    end;
end

end)()
Native[40]=(function()
-- Extracted original native helper 40; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function()
        local i=upvalue1.Character;
        return i and i.Parent and i or nil;
    end;
end

end)()
Native[45]=(function()
-- Extracted original native helper 45; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function(arg1)
        local w=upvalue1[arg1];
        if w~=nil then 
            return w or nil;end;
        w=upvalue2;
        for l in arg1:gmatch("[^%.]+")do 
            w=w and(w:FindFirstChild(l));end;
        local l,x=pcall(require,w);
        upvalue1[arg1]=l and type(x)=="table"and x or false;
        l=upvalue1[arg1]or nil;
        return l;
    end;
end

end)()
Native[49]=(function()
-- Extracted original native helper 49; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1)
        local l=upvalue1:FindFirstChild("Characters");
        local T,w,x=l and(l:FindFirstChild("Players")),l and(l:FindFirstChild("NPCs")),arg1 or{};
        if arg1 then 
            table.clear(arg1);end;
        if T then 
            for i,i in T:GetChildren()do 
                if i:IsA("Model")then 
                    table.insert(x,i);end;end;end;
        if w then 
            for i,i in w:GetChildren()do 
                if i:IsA("Model")then 
                    table.insert(x,i);end;end;end;
        return x;
    end;
end

end)()
Native[92]=(function()
-- Extracted original native helper 92; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1)
        local l=upvalue1("Modules.Characters.CharacterMotion");
        if l then 
            local T,w=pcall(l.GetPosition,arg1);
            if T then 
                if typeof(w)=="Vector3"then 
                    return w;end;end;end;
        l=arg1:FindFirstChild("HumanoidRootPart");
        return l and l.Position or nil;
    end;
end

end)()
Native[103]=(function()
-- Extracted original native helper 103; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function()
        local i=upvalue1();
        return i and i:FindFirstChild("HumanoidRootPart")or nil;
    end;
end

end)()
Native[2064]=(function()
-- Extracted original native helper 2064; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    local upvalue8=context[8];
    local upvalue9=context[9];
    local upvalue10=context[10];
    local upvalue11=context[11];
    local upvalue12=context[12];
    local upvalue13=context[13];
    return function(arg1)
        local F,D=arg1.root,os.clock();
        local N=D-arg1.started;
        if upvalue1.Running then 
            if upvalue2.DiveAimbot then 
                if F.Parent then 
                    if N>upvalue3.SaveWindowSeconds then 
                        return false;end;
                else 
                    return false;end;
            else 
                return false;end;
        else 
            return false;end;
        local T=upvalue4.GetMotionSample(F);
        if not(T)then 
            return N<0.15;end;
        N=upvalue5.CurrentCamera;
        if not N then 
            return false;end;
        local l=D-arg1.frameAt;
        arg1.frameAt=D;
        if upvalue6(arg1)then 
            return false;elseif upvalue7(arg1,F)then 
            return false;
        end;
        if not(upvalue8(arg1,F,T,upvalue9(),0.03))then 
            return true;end;
        local w,m,q,g=arg1.plan,T.Direction,arg1.choice,arg1.named;
        local S,j,M,s,Y=upvalue10(w,m.X,m.Z);
        if j>0 then 
            if M==1 then 
                if Y then 
                    if s>=0.5 then 
                        return false;end;
                else 
                    return false;end;end;end;
        M=upvalue11.GetFlatUnit(N.CFrame.LookVector,m);
        arg1=Vector3.new(-M.Z,0,M.X);
        Y=(M*g.Forward+arg1*g.Right).Unit;
        D,g,s=upvalue12(w,F,m,0.2617993877991494,0.01,Y,0.7853981633974483);
        if not s then 
            if m:Dot(Y)>=0.7061067811865476 then 
                if g>=S-0.004 then 
                    return true;end;
                if S<10 then 
                    if j<2.99 then 
                        if S-g<0.15 then 
                            F,N=upvalue10(w,D.X,D.Z);
                            if N<=j+0.01 then 
                                return true;end;end;end;end;end;end;
        D=upvalue13(D,m,12.566370614359172*l);
        g=(M*q.Forward+arg1*q.Right).Unit;
        T=math.atan2(g.X*m.Z-g.Z*m.X,g:Dot(m));
        w=upvalue4.RotateFlatDirection(D,-T);
        q.Forward,q.Right=w:Dot(M),w:Dot(arg1);
        return true;
    end;
end

end)()
Native[2920]=(function()
-- Extracted original native helper 2920; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    return function(arg1,arg2,arg3,arg4,arg5,arg6,arg7,arg8,arg9,arg10,arg11,arg12)
        local Y=upvalue1(arg3);
        if Y then 
            if typeof(arg5)~="Vector3"then 
                return false;end;
        else 
            return false;end;
        local T,Q,H,y=upvalue2(arg3)*upvalue3,upvalue4(arg3),Y+Vector3.new(0,upvalue5[6][upvalue5[5]].body,0),upvalue6(arg2,true,3*arg11,arg12);
        for l=1,arg2.n,1 do 
            Y=arg10+(l-1)*arg2.step+arg1.lead;
            y[l]=l<=arg9 and Y>=arg6 and Y<arg4 and H+T*math.clamp(Y-arg10+Q,0,arg4-arg10+Q)or false;end;
        if arg7 then 
            Q=arg8==-math.huge;
            arg9,H=upvalue6(arg2,false,Q and 3 or 3*arg11,Q and 1 or arg12),arg2.n;
            for l=1,H,1 do 
                arg3=arg10+(l-1)*arg2.step+arg1.lead;
                arg9[l]=arg3>=arg8 and arg3<arg4-0.3 and arg3<arg7.crossing and upvalue7(arg7,arg3)or false;end;end;
        arg8=arg1.goal;
        for l=-1,1,1 do 
            arg7=arg8 and(arg8.mouth+arg8.side*(l*0.7)-arg5)*upvalue3;
            arg9=arg7 and arg7.Magnitude or 0;
            if arg9>0.01 then 
                T,arg3=arg7.Unit,upvalue6(arg2,false,arg11,arg12);
                for w=1,arg2.n,1 do 
                    arg6=arg10+(w-1)*arg2.step+arg1.lead;
                    H=100*(arg6-arg4);
                    if arg6>=arg4 then 
                        if H<=arg9 then 
                            l=arg5+T*H;
                            arg3[w]=Vector3.new(l.X,arg5.Y+(arg1.standY-arg5.Y)*H/arg9,l.Z);
                        else 
                            arg3[w]=false;end;
                    else 
                        arg3[w]=false;end;end;end;end;
        return true;
    end;
end

end)()
Native[6428]=(function()
-- Extracted original native helper 6428; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1,arg2,arg3)
        local x,m,q,g,S,j,W,t,c,C,F,D,N,M=upvalue1[6][upvalue1[5]],-arg3,arg1.ox,arg1.oz,arg1.trav,arg1.ys,arg1.lift,arg1.targets,arg1.count,arg1.step,arg1.caps,arg1.got,arg1.held,math.huge;
        for T=1,c,1 do 
            N[T]=false;end;
        D[1]=0;
        D[2]=0;
        D[3]=0;
        local T,s,Y,Q=false,0,0,0;
        for H=1,arg1.n,1 do 
            local i=S[H];
            local S,y,L=q+arg2*i,g+arg3*i,j[H];
            local q,g=0,0;
            for j=1,c,1 do 
                i=t[j];
                local t=i.points[H];
                if t then 
                    if N[j]then 
                    else 
                        local c,_;
                        if i.tackle then 
                            local v,r=t.X-(S+arg2*x.tackleAhead),t.Z-(y+arg3*x.tackleAhead);
                            local G=math.max(math.abs(v*arg2+r*arg3)/x.tackleZ,math.abs(v*m+r*arg2)/x.tackleX,math.abs(t.Y-L-x.tackleDrop)/x.tackleY);
                            c,_=G<=1,1-G;
                            M=if c then M else math.min(M,G-1);
                        else 
                            local v,r=t.X-S,t.Z-y;
                            local S,y=(v*arg2+r*arg3)/x.saveZ,(v*m+r*arg2)/x.saveX;
                            r,v=math.sqrt(S*S+y*y),t.Y-L-x.saveDrop;
                            y=(v>0 and v-x.saveY-W[H]or-v-x.saveY)/x.saveY;
                            c,_=r<=1 and y<=0,1-r;
                            M=if c then M else math.min(M,math.max(r-1,0)+math.max(y,0)*0.5);end;
                        if c then 
                            N[j]=true;
                            T=if i.tackle then true else T;
                            local l=i.group;
                            local w=math.min(i.weight,F[l]-D[l]);
                            if w>0 then 
                                D[l]=D[l]+w;
                                q+=w;
                            else end;
                            w=math.max(g,_);
                            g=w;
                        else end;end;
                else end;end;
            if q>0 then 
                s=math.min(3,s+q);
                if s>=3 then 
                    Y,Q=H,g;
                    break;end;
                Y,Q=H,g;
            else end;end;
        if s<=0 then 
            return 10+M,0;end;
        return 3-s+(Y-1)*C-0.05*Q,s,Y,Q,T;
    end;
end

end)()
Native[7115]=(function()
-- Extracted original native helper 7115; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1,arg2,arg3)
        local x=math.atan2(arg2.X*arg1.Z-arg2.Z*arg1.X,arg2:Dot(arg1));
        if math.abs(x)<=arg3 then 
            return arg1;end;
        arg1=upvalue1.RotateFlatDirection;
        return arg1(arg2,math.clamp(x,-arg3,arg3));
    end;
end

end)()
Native[8262]=(function()
-- Extracted original native helper 8262; caller context bindings are not reconstructed.
return function(context)
    return function(arg1,arg2)
        local l,w=arg1.points,(arg2-arg1.from)/0.02+1;
        arg2=math.floor(w);
        if arg2<1 then 
            return l[1];end;
        if arg2>=#l then 
            return l[#l];end;
        return l[arg2]:Lerp(l[arg2+1],w-arg2);
    end;
end

end)()
Native[8305]=(function()
-- Extracted original native helper 8305; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    local upvalue8=context[8];
    local upvalue9=context[9];
    local upvalue10=context[10];
    local upvalue11=context[11];
    local upvalue12=context[12];
    local upvalue13=context[13];
    return function(arg1,arg2,arg3,arg4,arg5)
        local s,Y,Q,H=upvalue1();
        if not(s)then 
            return false;end;
        local T,y,L,_,v,r,G=arg1.plan,arg3 and arg3.ElapsedSeconds or 0,arg3 and arg3.WarpedSeconds or 0,arg3 and arg3.TravelScale or 1,arg3 and arg3.Distance or arg1.distance,arg3 and arg3.VerticalVelocity or upvalue2.InitialVerticalVelocity,arg3 and arg3.Gravity or upvalue2.GravityStudsPerSecondSquared;
        local f,V,O,a=upvalue3.GetTravel(L,v),math.max(0,upvalue2.DurationSeconds-y),math.floor((upvalue2.SaveWindowSeconds-y)/arg5)+1,math.floor((upvalue2.HitboxCurveSeconds-y)/arg5)+1;
        if O<1 then 
            return false;end;
        local l,e=arg2.Position,arg3==nil;
        for J=1,O,1 do 
            arg3=(J-1)*arg5;
            T.trav[J]=upvalue3.GetTravel(L+math.min(arg3,V)*_,v)-f;
            T.ys[J]=math.max(arg1.standY,l.Y+r*arg3+0.5*G*arg3*arg3);
            T.lift[J]=e and upvalue4[6][upvalue4[5]].lift*arg3/(1+0.5*upvalue4[6][upvalue4[5]].liftGravity*arg3*arg3)or 0;end;
        T.n,T.step,T.ox,T.oz=O,arg5,l.X,l.Z;
        T.count=0;
        T.wait=false;
        T.carrier=s=="carrier";
        if s=="carrier"then 
            return upvalue5(arg1,T,Y,a);end;
        if s=="locked"then 
            v,arg2=upvalue6(Q.VolleyArriveAt)and math.max(Q.VolleyArriveAt,arg4)or arg4,upvalue7("Modules.Ball.VolleyLockOn");
            l,e=pcall(arg2.GetLockedPosition,Q,H,Y,v);
            e=if l then if typeof(e)~="Vector3"then upvalue8(Y)else e else(upvalue8(Y));
            y,r=-math.huge,-math.huge;
            return upvalue9(arg1,T,Y,v,e,y,nil,r,a,arg4,1,1);end;
        y=upvalue10(arg1.samples,Q,H,arg4,(O-1)*arg5+arg1.lead+0.02,arg1.goal);
        if arg1.threatKey~=y.key or arg4-arg1.threatChecked>=0.05 then 
            G,_,arg3,r=upvalue11(Q,H,arg4);
            arg1.threatChecked=arg4;
            if G then 
                arg1.threatKey,arg1.threatAt=y.key,arg4+G;
                arg1.striker=_;
                arg1.laterAt=arg3 and arg4+arg3;
                arg1.later=r;elseif arg1.threatKey~=y.key then 
                arg1.threatKey=y.key;
                arg1.threatAt=nil;
                arg1.striker=nil;
                arg1.laterAt=nil;
                arg1.later=nil;
            end;end;
        e,Q,O,f=arg1.threatAt,arg1.striker,arg1.laterAt,arg1.later;
        if O then 
            if e then 
                if e<=arg4 then 
                    v=nil;
                    e,Q,O=O,f,v;
                else end;
            else end;
        else end;
        if e then 
            if e>arg4 then 
                if Q then 
                    if Q.Parent then 
                        if not(O and O>e+0.1 and f and f~=Q and f.Parent)then 
                            V,Y,G=upvalue12(y,e),e-0.3,-math.huge;
                            return upvalue9(arg1,T,Q,e,V,Y,y,G,a,arg4,1,1);end;
                        H,L,arg2,arg5=upvalue9(arg1,T,Q,e,upvalue12(y,e),e-0.3,y,-math.huge,a,arg4,0.5,2),upvalue12(y,O),O-0.3,e-0.3;
                        if H then 
                            return true;elseif upvalue9(arg1,T,f,O,L,arg2,y,arg5,a,arg4,0.5,3)then 
                            return true;
                        end;end;end;end;end;
        return upvalue13(arg1,T,y,arg4);
    end;
end

end)()
Native[8757]=(function()
-- Extracted original native helper 8757; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function(arg1,arg2)
        local x,m=upvalue1[6][upvalue1[5]],arg1.n;
        for T=1,m,1 do 
            local m,q,g=arg1.count;
            for S=1,m,1 do 
                local m=arg1.targets[S];
                S=m.points[T];
                local j=S and(if q then m.weight>q else not q);
                if j then 
                    local j=S.Y-arg1.ys[T]-x.saveDrop;
                    if((S-arg2)*upvalue2).Magnitude<=arg1.trav[T]+(m.tackle and x.tackleAhead or x.saveZ*0.5)then 
                        if m.tackle then 
                            local l=m.weight;
                            q,g=l,S;
                        else 
                            if j<=x.saveY+arg1.lift[T]then 
                                if j>=-x.saveY then 
                                    local i=m.weight;
                                    q,g=i,S;
                                else end;
                            else end;end;
                    else end;
                else end;end;
            if g then 
                return g;end;end;
        return nil;
    end;
end

end)()
Native[12711]=(function()
-- Extracted original native helper 12711; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    return function(arg1,arg2,arg3)
        local W,t=pcall(upvalue1("Client.Gameplay.Ball.Renderer").GetTargetPosition,nil,arg1.root.Position);
        if W then 
            if typeof(t)~="Vector3"then 
                return false;end;
        else 
            return false;end;
        local T,c,C=upvalue2(arg3)*upvalue3,upvalue4(arg3)*upvalue5.AutoTackleLead/100,arg1.goal;
        W=C and(C.mouth-t)*upvalue3;
        C,arg3=W and W.Magnitude>0.01 and W.Unit*(upvalue6[6][upvalue6[5]].saveX*0.5)or Vector3.zero,upvalue7(arg2,false,3,1);
        for l=1,arg2.n,1 do 
            arg3[l]=t+C+T*math.min((l-1)*arg2.step+arg1.lead+c,0.35);end;
        arg2.wait=true;
        return true;
    end;
end

end)()
Native[13549]=(function()
-- Extracted original native helper 13549; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function(arg1,arg2,arg3,arg4)
        local q,g=upvalue1(arg2,false,3,1),arg2.n;
        for T=1,g,1 do 
            local g=arg4+(T-1)*arg2.step+arg1.lead;
            q[T]=g<arg3.crossing and upvalue2(arg3,g)or false;end;
        return true;
    end;
end

end)()
Native[14510]=(function()
-- Extracted original native helper 14510; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    return function(arg1,arg2,arg3,arg4,arg5,arg6,arg7,arg8)
        local t,c,C=-arg3,math.huge,arg2;
        while t<=arg3+1.0E-6 do 
            local m=upvalue1.RotateFlatDirection(arg2,t);
            m=if arg7 then(upvalue2(m,arg7,arg8))else m;
            local T=upvalue3(arg1,m.X,m.Z)+arg6*math.acos(math.clamp(m:Dot(arg5),-1,1));
            if T<c then 
                c,C=T,m;
            else end;
            t=t+arg4;end;
        return C,c;
    end;
end

end)()
Native[15578]=(function()
-- Extracted original native helper 15578; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    local upvalue8=context[8];
    local upvalue9=context[9];
    return function(arg1,arg2,arg3,arg4)
        local C=upvalue1(arg3);
        if not(C)then 
            return false;end;
        local T=upvalue2("Modules.Actions.Dodge");
        local l,F=pcall(T and T.IsDribbling,arg3);
        if l and F then 
            return upvalue3(arg1,arg2,arg3);elseif arg4<1 then 
            return upvalue3(arg1,arg2,arg3);
        end;
        l,T,F=upvalue4(arg3)*upvalue5,upvalue6(arg3)*upvalue7.AutoTackleLead/100,arg1.goal;
        arg3=((F and F.mouth or arg1.root.Position)-C)*upvalue5;
        arg3=arg3.Magnitude>0.01 and arg3.Unit or Vector3.zero;
        F=arg3*l:Dot(arg3);
        local w,x=l-F,C+Vector3.new(0,upvalue8[6][upvalue8[5]].body,0);
        arg3=w.Magnitude>0.5 and 3 or 1;
        for m=1,arg3,1 do 
            C,l=m==1 and 1 or(m==2 and-1 or 0),upvalue9(arg2,true,3/arg3,1);
            for q=1,arg2.n,1 do 
                if q<=arg4 then 
                    m=(q-1)*arg2.step+arg1.lead+T;
                    l[q]=x+F*m+w*(C*math.min(m,0.35));
                else 
                    l[q]=false;end;end;end;
        return true;
    end;
end

end)()
local function logicalBindings(raw,cellSlots)
 return setmetatable({}, {
  __index=function(_,index)
   local value=raw[index]
   if cellSlots[index]then return value[6][value[5]]end
   return value
  end,
  __newindex=function(_,index,value)
   if cellSlots[index]then local cell=raw[index];cell[6][cell[5]]=value
   else raw[index]=value end
  end,
 })
end
return function(context)
 assert(type(context)=='table'and type(context.Resolve)=='function','Resolve dependency is required')
 assert(type(context.Settings)=='table'and type(context.Runtime)=='table'and type(context.Automation)=='table','Shared state is required')
 assert(context.Player and context.Players and context.Workspace and context.ReplicatedStorage and context.RunService,'Game services are required')
 local dive=assert(context.Resolve('Modules.Actions.GoalkeeperDive'),'GoalkeeperDive module missing')
 local originalChoice=assert(context.OriginalDirectionChoice or dive.GetDirectionChoice,'Native direction chooser missing')
 local objects,implementations={},{}
 objects[1]=function(...)local callback=assert(implementations[1],"Unbound goalkeeper dependency 1");return callback(...)end
 objects[2]={}
 objects[3]=function(...)local callback=assert(implementations[3],"Unbound goalkeeper dependency 3");return callback(...)end
 objects[4]=function(...)local callback=assert(implementations[4],"Unbound goalkeeper dependency 4");return callback(...)end
 objects[5]=function(...)local callback=assert(implementations[5],"Unbound goalkeeper dependency 5");return callback(...)end
 objects[6]=function(...)local callback=assert(implementations[6],"Unbound goalkeeper dependency 6");return callback(...)end
 objects[7]=function(...)local callback=assert(implementations[7],"Unbound goalkeeper dependency 7");return callback(...)end
 objects[8]=function(...)local callback=assert(implementations[8],"Unbound goalkeeper dependency 8");return callback(...)end
 objects[9]=function(...)local callback=assert(implementations[9],"Unbound goalkeeper dependency 9");return callback(...)end
 objects[10]=function(...)local callback=assert(implementations[10],"Unbound goalkeeper dependency 10");return callback(...)end
 objects[11]=function(...)local callback=assert(implementations[11],"Unbound goalkeeper dependency 11");return callback(...)end
 objects[12]=function(...)local callback=assert(implementations[12],"Unbound goalkeeper dependency 12");return callback(...)end
 objects[13]=function(...)local callback=assert(implementations[13],"Unbound goalkeeper dependency 13");return callback(...)end
 objects[14]=function(...)local callback=assert(implementations[14],"Unbound goalkeeper dependency 14");return callback(...)end
 objects[15]=function(...)local callback=assert(implementations[15],"Unbound goalkeeper dependency 15");return callback(...)end
 objects[16]=function(...)local callback=assert(implementations[16],"Unbound goalkeeper dependency 16");return callback(...)end
 objects[17]=function(...)local callback=assert(implementations[17],"Unbound goalkeeper dependency 17");return callback(...)end
 objects[18]=function(...)local callback=assert(implementations[18],"Unbound goalkeeper dependency 18");return callback(...)end
 objects[19]=function(...)local callback=assert(implementations[19],"Unbound goalkeeper dependency 19");return callback(...)end
 objects[21]={}
 objects[22]=function(...)local callback=assert(implementations[22],"Unbound goalkeeper dependency 22");return callback(...)end
 objects[23]=function(...)local callback=assert(implementations[23],"Unbound goalkeeper dependency 23");return callback(...)end
 objects[24]=function(...)local callback=assert(implementations[24],"Unbound goalkeeper dependency 24");return callback(...)end
 objects[25]=function(...)local callback=assert(implementations[25],"Unbound goalkeeper dependency 25");return callback(...)end
 objects[26]={}
 objects[27]={}
 objects[28]={}
 objects[29]={}
 objects[30]={}
 objects[31]={}
 objects[32]={}
 objects[33]={}
 objects[34]={}
 objects[35]={}
 objects[36]=function(...)local callback=assert(implementations[36],"Unbound goalkeeper dependency 36");return callback(...)end
 objects[37]=function(...)local callback=assert(implementations[37],"Unbound goalkeeper dependency 37");return callback(...)end
 objects[38]={}
 objects[39]={}
 objects[40]=function(...)local callback=assert(implementations[40],"Unbound goalkeeper dependency 40");return callback(...)end
 objects[41]=function(...)local callback=assert(implementations[41],"Unbound goalkeeper dependency 41");return callback(...)end
 objects[42]=function(...)local callback=assert(implementations[42],"Unbound goalkeeper dependency 42");return callback(...)end
 objects[43]=function(...)local callback=assert(implementations[43],"Unbound goalkeeper dependency 43");return callback(...)end
 objects[44]=function(...)local callback=assert(implementations[44],"Unbound goalkeeper dependency 44");return callback(...)end
 objects[45]=function(...)local callback=assert(implementations[45],"Unbound goalkeeper dependency 45");return callback(...)end
 objects[46]=function(...)local callback=assert(implementations[46],"Unbound goalkeeper dependency 46");return callback(...)end
 objects[47]={}
 objects[48]={}
 objects[49]={}
 objects[50]=function(...)local callback=assert(implementations[50],"Unbound goalkeeper dependency 50");return callback(...)end
 objects[51]=function(...)local callback=assert(implementations[51],"Unbound goalkeeper dependency 51");return callback(...)end
 objects[52]=function(...)local callback=assert(implementations[52],"Unbound goalkeeper dependency 52");return callback(...)end
 objects[53]={}
 objects[54]=function(...)local callback=assert(implementations[54],"Unbound goalkeeper dependency 54");return callback(...)end
 objects[55]=function(...)local callback=assert(implementations[55],"Unbound goalkeeper dependency 55");return callback(...)end
 objects[56]={}
 objects[57]={}
 objects[58]={}
 objects[59]={}
 objects[2][6]=objects[2]
 objects[2][5]=4
 objects[21][1]=objects[5]
 objects[21][2]=context.Player
 objects[21][3]=objects[36]
 objects[21][4]=objects[37]
 objects[21][5]=objects[38]
 objects[26][1]=objects[38]
 objects[28][1]=objects[5]
 objects[28][2]=objects[38]
 objects[28][3]=objects[4]
 objects[29][1]=objects[5]
 objects[29][2]=objects[40]
 objects[29][3]=objects[41]
 objects[29][4]=objects[37]
 objects[29][5]=objects[4]
 objects[30][1]=objects[5]
 objects[30][2]=objects[38]
 objects[30][3]=context.Player
 objects[30][4]=objects[4]
 objects[31][1]=objects[5]
 objects[31][2]=objects[4]
 objects[31][3]=objects[38]
 objects[31][4]=Vector3.new(1,0,1)
 objects[31][5]=context.Players
 objects[31][6]=context.Player
 objects[32][1]=objects[5]
 objects[32][2]=objects[4]
 objects[32][3]=context.Workspace
 objects[33][1]=objects[42]
 objects[33][2]=objects[43]
 objects[33][3]=Vector3.new(1,0,1)
 objects[33][4]=objects[18]
 objects[34][1]=originalChoice
 objects[34][2]=context.Settings
 objects[34][3]=context.Automation
 objects[34][4]=objects[44]
 objects[35][1]=context.Runtime
 objects[35][2]=objects[5]
 objects[35][3]=objects[38]
 objects[35][4]=objects[45]
 objects[35][5]=context.Workspace
 objects[35][6]=context.Player
 objects[35][7]=objects[36]
 objects[35][8]=objects[40]
 objects[35][9]=objects[41]
 objects[35][10]=objects[6]
 objects[35][11]=objects[23]
 objects[35][12]=objects[24]
 objects[35][13]=context.Settings
 objects[35][14]=context.Players
 objects[35][15]=objects[46]
 objects[35][16]=context.RunService
 objects[35][17]=context.Automation
 objects[38][6]=objects[38]
 objects[38][5]=4
 objects[38][4]=objects[48]
 objects[39][1]=objects[5]
 objects[39][2]=objects[38]
 objects[47][1]=objects[5]
 objects[47][2]=objects[38]
 objects[47][3]=objects[45]
 objects[48][1]="Silent Aim FOV"
 objects[48][2]="Actors"
 objects[48][3]="KickReleased"
 objects[48][4]="F"
 objects[48][5]="Cancel"
 objects[48][6]="Mini Kick Distance"
 objects[48][7]=205
 objects[48][8]="Release"
 objects[48][9]="Unload"
 objects[48][10]=0.03
 objects[48][11]="Team2"
 objects[48][12]="Client.Gameplay.Ball.Renderer"
 objects[48][13]="GK React To Misses"
 objects[48][14]="Volley"
 objects[48][15]="Left"
 objects[48][16]="Left Arm"
 objects[48][17]="Pressure Pass"
 objects[48][18]=0.06
 objects[48][19]="Modules.Characters.Ragdoll"
 objects[48][20]="Vector3"
 objects[48][21]=400
 objects[48][22]="ViewportSize"
 objects[48][23]="RainbowFlick"
 objects[48][24]=14
 objects[48][25]=12
 objects[48][26]=1.5
 objects[48][27]=1
 objects[48][28]="Auto Rematch"
 objects[48][29]=0.025
 objects[48][30]="ScreenGui"
 objects[48][31]="Shot Aimbot"
 objects[48][32]="Modules.Actions.SlideTackle"
 objects[48][33]=0.6
 objects[48][34]="Auto Volley FOV"
 objects[48][35]="Mini"
 objects[48][36]=255
 objects[48][37]="RF"
 objects[48][38]="Target Post"
 objects[48][39]="Dive Aimbot"
 objects[48][40]=100
 objects[48][41]="GK Manual Override"
 objects[48][42]=55
 objects[48][43]="ClientService"
 objects[48][44]="table"
 objects[48][45]="Dribble"
 objects[48][46]="Right Leg"
 objects[48][47]="Auto Press"
 objects[48][48]="Zombie"
 objects[48][49]="_inventory"
 objects[48][50]="Modules.Actions.KickCore"
 objects[48][51]="KickChargeCanceled"
 objects[48][52]="GetMuzzleCFrame"
 objects[48][53]="H"
 objects[48][54]="Right"
 objects[48][55]="Auto Dribble As Goalkeeper"
 objects[48][56]="LocalActor"
 objects[48][57]=200
 objects[48][58]=110
 objects[48][59]="Data"
 objects[48][60]="Modules.Characters.CombatHitboxes"
 objects[48][61]="Modules.Characters.Stun"
 objects[48][62]="GK Backward Dives"
 objects[48][63]="Client.Gameplay.ActorTeams"
 objects[48][64]="left"
 objects[48][65]="Goalkeeper"
 objects[48][66]="Instance"
 objects[48][67]="Player ESP"
 objects[48][68]="Modules.Gameplay.Controls"
 objects[48][69]=0.001
 objects[48][70]=0.2
 objects[48][71]=0.05
 objects[48][72]=0.04
 objects[48][73]=0.12
 objects[48][74]=0.01
 objects[48][75]="Modules.Gameplay.HitboxSettings"
 objects[48][76]=16
 objects[48][77]=0.15
 objects[48][78]="NPC"
 objects[48][79]="Run"
 objects[48][80]="Modules.Gameplay.GoalkeeperPrediction"
 objects[48][81]="function"
 objects[48][82]=15
 objects[48][83]="SetStandard"
 objects[48][84]="Modules.Characters.Grounding"
 objects[48][85]="Modules.Actions.ChargePathVelocity"
 objects[48][86]=4
 objects[48][87]="Forward"
 objects[48][88]=0.25
 objects[48][89]="Update"
 objects[48][90]=60
 objects[48][91]="Modules.Actions.ShotAimAssist"
 objects[48][92]="Pass Lane Clearance"
 objects[48][93]=8
 objects[48][94]="Modules.Characters.Actors"
 objects[48][95]="RunService"
 objects[48][96]="Modules.Actions.ActionChargeState"
 objects[48][97]="Modules.Actions.GoalkeeperDive"
 objects[48][98]=150
 objects[48][99]="Mouse"
 objects[48][100]=0.17453292519943295
 objects[48][101]=0.8
 objects[48][102]=20
 objects[48][103]=0.005
 objects[48][104]="O"
 objects[48][105]="Tackle"
 objects[48][106]=180
 objects[48][107]="Practice"
 objects[48][108]="Landing Marker"
 objects[48][109]="number"
 objects[48][110]="Modules.Actions.ActionMovement"
 objects[48][111]="Line"
 objects[48][112]="Kali Hub"
 objects[48][113]="HumanoidRootPart"
 objects[48][114]=470
 objects[48][115]="Ball ESP"
 objects[48][116]="Anti Knockback"
 objects[48][117]="Silent Mode"
 objects[48][118]="Model"
 objects[48][119]=0.5
 objects[48][120]="Clients"
 objects[48][121]=0.35
 objects[48][122]="Shot Placement"
 objects[48][123]="Kick"
 objects[48][124]="Lob Volley Spin Camera"
 objects[48][125]="ScriptContext"
 objects[48][126]="Shot"
 objects[48][127]=24
 objects[48][128]="KickChargeUpdated"
 objects[48][129]="Blatant"
 objects[48][130]="Modules.Actions.KickPowerups"
 objects[48][131]="Modules.Actions.Sprint"
 objects[48][132]="Auto Tackle As Goalkeeper"
 objects[48][133]="Head"
 objects[48][134]=1.0471975511965976
 objects[48][135]="Auto Bicycle Range"
 objects[48][136]="UserInputService"
 objects[48][137]="string"
 objects[48][138]="Player Chams"
 objects[48][139]=300
 objects[48][140]=2.5
 objects[48][141]=0.17
 objects[48][142]=90
 objects[48][143]=0.7
 objects[48][144]="Warmup"
 objects[48][145]="Always"
 objects[48][146]="LeftUpperArm"
 objects[48][147]=1000
 objects[48][148]="Dive Aimbot FOV"
 objects[48][149]="Charge"
 objects[48][150]="Goal"
 objects[48][151]="GK Air Dives"
 objects[48][152]="RB"
 objects[48][153]="ActionSession"
 objects[48][154]="Incoming Shots"
 objects[48][155]="Left Leg"
 objects[48][156]="Recovery"
 objects[48][157]=0.8660254037844387
 objects[48][158]="Client.Gameplay.Actions.Aim"
 objects[48][159]="FireEquipped"
 objects[48][160]="Away From Keeper"
 objects[48][161]=0
 objects[48][162]="Modules.Actions.AssistedPass"
 objects[48][163]="Circle"
 objects[48][164]="Chip"
 objects[48][165]="Legit"
 objects[48][166]="LowerTorso"
 objects[48][167]="Workspace"
 objects[48][168]=false
 objects[48][169]="Start"
 objects[48][170]="Bottom"
 objects[48][171]="Client.Gameplay.PracticeSession"
 objects[48][172]="Toggle"
 objects[48][173]="K"
 objects[48][174]=0.85
 objects[48][175]="flight"
 objects[48][176]="RightUpperLeg"
 objects[48][177]=true
 objects[48][178]="Dot"
 objects[48][179]=0.45
 objects[48][180]="Modules.Ball.Physics"
 objects[48][181]=120
 objects[48][182]="Shooting"
 objects[48][183]="Remotes"
 objects[48][184]=0.003
 objects[48][185]="Done"
 objects[48][186]="Finish"
 objects[48][187]=64
 objects[48][188]="right"
 objects[48][189]=10
 objects[48][190]=10155360168
 objects[48][191]=80
 objects[48][192]=3
 objects[48][193]="Show Volley Pass FOV"
 objects[48][194]="Wall Volley Range"
 objects[48][195]="ViewModel"
 objects[48][196]=1054526971
 objects[48][197]=2
 objects[48][198]="Auto"
 objects[48][199]="Client.Gameplay.Actions.SlideTackleInput"
 objects[48][200]="Shot FOV"
 objects[49][1]=objects[40]
 objects[49][2]=objects[46]
 objects[49][3]=context.Resolve("Modules.Actions.ActionMotion")
 objects[49][4]=objects[5]
 objects[49][5]=context.Settings
 objects[49][6]=Vector3.new(1,0,1)
 objects[49][7]=objects[38]
 objects[49][8]=objects[50]
 objects[49][9]=objects[15]
 objects[49][10]=objects[51]
 objects[49][11]=context.Resolve("Modules.Actions.GoalkeeperDive")
 objects[49][12]=objects[4]
 objects[49][13]=objects[52]
 objects[49][14]=objects[14]
 objects[49][15]=objects[17]
 objects[49][16]=objects[53]
 objects[49][17]=objects[54]
 objects[49][18]=context.RunService
 objects[49][19]=objects[55]
 objects[53][6]=objects[53]
 objects[53][5]=4
 objects[56][1]=objects[2]
 objects[56][2]=objects[5]
 objects[56][3]=objects[38]
 objects[56][4]=(context.Resolve("Modules.Actions.GoalkeeperDive"))["Constants"]
 objects[57][1]=context.Player
 objects[57][2]=objects[4]
 objects[57][3]=objects[38]
 objects[58][1]=objects[5]
 objects[58][2]=objects[45]
 objects[58][3]=context.Workspace
 objects[58][4]=objects[38]
 objects[58][5]=Vector3.new(1,0,1)
 objects[59][1]=objects[53]
 implementations[1]=DiveFactories.ReadPhase(logicalBindings({[1]=objects[5],[2]=context.Player,[3]=objects[36],[4]=objects[37],[5]=objects[38]},{[5]=true}))
 implementations[3]=Native[15578]({[1]=objects[6],[2]=objects[5],[3]=objects[22],[4]=objects[23],[5]=Vector3.new(1,0,1),[6]=objects[24],[7]=context.Settings,[8]=objects[2],[9]=objects[25]})
 implementations[4]=DiveFactories.Finite(logicalBindings({[1]=objects[38]},{[1]=true}))
 implementations[5]=context.Resolve
 implementations[6]=Native[92]({[1]=objects[5]})
 implementations[7]=Native[2920]({[1]=objects[6],[2]=objects[23],[3]=Vector3.new(1,0,1),[4]=objects[24],[5]=objects[2],[6]=objects[25],[7]=objects[10]})
 implementations[8]=DiveFactories.SampleFlight(logicalBindings({[1]=objects[5],[2]=objects[38],[3]=objects[4]},{[2]=true}))
 implementations[9]=DiveFactories.VolleyThreat(logicalBindings({[1]=objects[5],[2]=objects[40],[3]=objects[41],[4]=objects[37],[5]=objects[4]},{}))
 implementations[10]=Native[8262]({})
 implementations[11]=Native[13549]({[1]=objects[25],[2]=objects[10]})
 implementations[12]=DiveFactories.StopAfterCatch(logicalBindings({[1]=objects[5],[2]=objects[38],[3]=context.Player,[4]=objects[4]},{[2]=true}))
 implementations[13]=DiveFactories.StopInvalidContact(logicalBindings({[1]=objects[5],[2]=objects[4],[3]=objects[38],[4]=Vector3.new(1,0,1),[5]=context.Players,[6]=context.Player},{[3]=true}))
 implementations[14]=Native[8305]({[1]=objects[1],[2]=(context.Resolve("Modules.Actions.GoalkeeperDive"))["Constants"],[3]=context.Resolve("Modules.Actions.GoalkeeperDive"),[4]=objects[2],[5]=objects[3],[6]=objects[4],[7]=objects[5],[8]=objects[6],[9]=objects[7],[10]=objects[8],[11]=objects[9],[12]=objects[10],[13]=objects[11]})
 implementations[15]=DiveFactories.Clock(logicalBindings({[1]=objects[5],[2]=objects[4],[3]=context.Workspace},{}))
 implementations[16]=Native[6428]({[1]=objects[2]})
 implementations[17]=DiveFactories.OptimizeDirection(logicalBindings({[1]=objects[42],[2]=objects[43],[3]=Vector3.new(1,0,1),[4]=objects[18]},{}))
 implementations[18]=Native[7115]({[1]=context.Resolve("Modules.Actions.GoalkeeperDive")})
 implementations[19]=DiveFactories.DirectionChoiceHook(logicalBindings({[1]=originalChoice,[2]=context.Settings,[3]=context.Automation,[4]=objects[44]},{}))
 implementations[22]=Native[12711]({[1]=objects[5],[2]=objects[23],[3]=Vector3.new(1,0,1),[4]=objects[24],[5]=context.Settings,[6]=objects[2],[7]=objects[25]})
 implementations[23]=Native[11]({[1]=objects[5]})
 implementations[24]=DiveFactories.DisplayDelay(logicalBindings({[1]=objects[5],[2]=objects[38]},{[2]=true}))
 implementations[25]=DiveFactories.AddTrack(logicalBindings({},{}))
 implementations[36]=Native[2]({[1]=objects[5]})
 implementations[37]=DiveFactories.EligibleActor(logicalBindings({[1]=objects[5],[2]=objects[38],[3]=objects[45]},{[2]=true}))
 implementations[40]=Native[40]({[1]=context.Player})
 implementations[41]=Native[49]({[1]=context.Workspace})
 implementations[42]=Native[14510]({[1]=context.Resolve("Modules.Actions.GoalkeeperDive"),[2]=objects[18],[3]=objects[16]})
 implementations[43]=Native[8757]({[1]=objects[2],[2]=Vector3.new(1,0,1)})
 implementations[44]=DiveFactories.PrepareDive(logicalBindings({[1]=objects[40],[2]=objects[46],[3]=context.Resolve("Modules.Actions.ActionMotion"),[4]=objects[5],[5]=context.Settings,[6]=Vector3.new(1,0,1),[7]=objects[38],[8]=objects[50],[9]=objects[15],[10]=objects[51],[11]=context.Resolve("Modules.Actions.GoalkeeperDive"),[12]=objects[4],[13]=objects[52],[14]=objects[14],[15]=objects[17],[16]=objects[53],[17]=objects[54],[18]=context.RunService,[19]=objects[55]},{[7]=true,[16]=true}))
 implementations[45]=Native[26]({[1]=objects[40],[2]=objects[5]})
 implementations[46]=Native[103]({[1]=objects[40]})
 implementations[50]=DiveFactories.ReadTuning(logicalBindings({[1]=objects[2],[2]=objects[5],[3]=objects[38],[4]=(context.Resolve("Modules.Actions.GoalkeeperDive"))["Constants"]},{[1]=true,[3]=true}))
 implementations[51]=DiveFactories.ReadPingDelay(logicalBindings({[1]=context.Player,[2]=objects[4],[3]=objects[38]},{[3]=true}))
 implementations[52]=DiveFactories.GoalFrame(logicalBindings({[1]=objects[5],[2]=objects[45],[3]=context.Workspace,[4]=objects[38],[5]=Vector3.new(1,0,1)},{[4]=true}))
 implementations[54]=DiveFactories.StopUpdater(logicalBindings({[1]=objects[53]},{[1]=true}))
 implementations[55]=Native[2064]({[1]=context.Runtime,[2]=context.Settings,[3]=(context.Resolve("Modules.Actions.GoalkeeperDive"))["Constants"],[4]=context.Resolve("Modules.Actions.GoalkeeperDive"),[5]=context.Workspace,[6]=objects[12],[7]=objects[13],[8]=objects[14],[9]=objects[15],[10]=objects[16],[11]=context.Resolve("Modules.Actions.ActionMotion"),[12]=objects[17],[13]=objects[18]})

 local function tracking()return objects[53][6][objects[53][5]]end
 local function stop()
  local active=tracking()
  if active then
   if active.connection then active.connection:Disconnect()end
   objects[53][6][objects[53][5]]=nil
  end
 end
 -- Optional Forbidden switches filter the original volley threat branch.
 local originalThreat=implementations[9]
 implementations[9]=function(...)
  if context.Settings.CoverVolley==false then return nil end
  return originalThreat(...)
 end
 local update=implementations[55]
 implementations[55]=function(state)
  if context.IsDiveAllowed and not context.IsDiveAllowed()then return false end
  return update(state)
 end
 return {Prepare=objects[44],ReadPhase=objects[1],ReadTuning=objects[50],GoalFrame=objects[52],
  Stop=stop,GetTracking=tracking,OriginalBootstrapRecovered=false}
end

end)()
-- Forbidden lifecycle for the recovered ordinary Dive algorithms. New wiring.
local env=getgenv()
local previous=env.ForbiddenDiveAim
local saved=previous and table.clone(previous.Settings)
if previous and type(previous.Destroy)=='function'then previous.Destroy()end
local players=game:GetService('Players')
local player=players.LocalPlayer
local replicated=game:GetService('ReplicatedStorage')
local run=game:GetService('RunService')
local cache={}
local function resolve(path)
 if cache[path]~=nil then return cache[path]end
 local node=replicated
 for name in path:gmatch('[^.]+')do node=node and node:FindFirstChild(name)end
 if not node then return nil end
 local ok,value=pcall(require,node)
 if ok and type(value)=='table'then cache[path]=value;return value end
 return nil
end
local dive=assert(resolve('Modules.Actions.GoalkeeperDive'))
local match=assert(resolve('Modules.Gameplay.MatchSettings'))
local renderer=assert(resolve('Client.Gameplay.Ball.Renderer'))
local dodge=assert(resolve('Modules.Actions.Dodge'))
local ragdoll=assert(resolve('Modules.Characters.Ragdoll'))
local settings={DiveAimbot=false,DiveAimFov=180,Range=65,CoverVolley=false,AutoTackleLead=100}
if saved then for key,value in saved do if type(settings[key])==type(value)then settings[key]=value end end end
local runtime={Running=true}
local stats={aimed=0,plans=0,errors={},maxPlanMs=0}
local function allowed()
 if not runtime.Running or not settings.DiveAimbot then return false end
 local model=player.Character
 local hum=model and model:FindFirstChildOfClass('Humanoid')
 local root=model and model:FindFirstChild('HumanoidRootPart')
 if not hum or hum.Health<=0 or not root or not match.IsGoalkeeperCharacter(model)then return false end
 if ragdoll.IsActorRagdolled(model)or dodge.IsDribbling(model)then return false end
 local keeper=env.KaliRecoveredKeeper
 if keeper and keeper.IsExecutingDive and keeper.IsExecutingDive()then return false end
 local pass=env.ForbiddenPassAssist
 if pass and pass.IsOffensiveBusy and pass.IsOffensiveBusy()then return false end
 local shot=env.KaliRecoveredShotAim
 if shot and shot.IsOwnVolleyCombo and shot.IsOwnVolleyCombo()then return false end
 local ball=renderer.GetPosition()
 if typeof(ball)~='Vector3'then return false end
 local range=type(settings.Range)=='number'and settings.Range==settings.Range and math.clamp(settings.Range,1,500)or 65
 if(ball-root.Position).Magnitude>range then return false end
 return true
end
local automation=setmetatable({},{__index=function(_,key)
 if key=='keeperDiving'then
  local keeper=env.KaliRecoveredKeeper
  return keeper and keeper.IsExecutingDive and keeper.IsExecutingDive()or false
 end
end})
local original=dive.GetDirectionChoice
local core=createRecoveredDive({Resolve=resolve,Settings=settings,Runtime=runtime,Automation=automation,
 Player=player,Players=players,Workspace=workspace,ReplicatedStorage=replicated,RunService=run,
 OriginalDirectionChoice=original,IsDiveAllowed=allowed})
local function recordError(value)
 if #stats.errors<10 then stats.errors[#stats.errors+1]=tostring(value):sub(1,350)end
end
local replacement=function(inputDirection,cameraFrame,fallback,...)
 local choice=original(inputDirection,cameraFrame,fallback,...)
 local admitted,canAim=pcall(allowed)
 if not admitted then recordError(canAim);return choice end
 if not canAim or not cameraFrame then return choice end
 local phase=core.ReadPhase()
 if phase=='locked'and settings.CoverVolley==false then return choice end
 local tackle=env.KaliRecoveredTackle
 if tackle and tackle.Settings and type(tackle.Settings.AutoTackleLead)=='number'then settings.AutoTackleLead=tackle.Settings.AutoTackleLead end
 local started=os.clock()
 local ok,selected=pcall(core.Prepare,choice,cameraFrame,fallback)
 stats.plans+=1;stats.maxPlanMs=math.max(stats.maxPlanMs,(os.clock()-started)*1000)
 if not ok then recordError(selected);core.Stop();return choice end
 if selected then stats.aimed+=1;return selected end
 return choice
end
dive.GetDirectionChoice=replacement
local api={Settings=settings,Stats=stats,Version='2026-12-03-r64-fresh-dive-flight'}
function api.SetEnabled(value)
 settings.DiveAimbot=value==true
 if not settings.DiveAimbot then core.Stop()end
end
function api.Status()
 return{enabled=settings.DiveAimbot,connected=runtime.Running,tracking=core.GetTracking()~=nil,
  aimed=stats.aimed,plans=stats.plans,errors=#stats.errors,maxPlanMs=stats.maxPlanMs,
  coverVolley=settings.CoverVolley,source='ordinary-2026-11-29',originalNativeCore=true}
end
function api.Probe()return{phase=core.ReadPhase(),tuning=core.ReadTuning(),actionsSent=false}end
function api.Destroy()
 if not runtime.Running then return end
 runtime.Running=false;core.Stop()
 if dive.GetDirectionChoice==replacement then dive.GetDirectionChoice=original end
 if env.ForbiddenDiveAim==api then env.ForbiddenDiveAim=nil end
end
env.ForbiddenDiveAim=api
print('KALI_DIVE_AIM_R20_ORDINARY_READY')
return api

end)()
end

if not getgenv().KaliRecoveredAutoDribble or getgenv().KaliRecoveredAutoDribble.Version~='2026-12-03-r83-dribble-role-toggle' then
(function()
-- Partial recovery: Auto Dribble only. No remote loader.
local builders={}
builders.Trajectory=function(context)
local upv1=context[1]
local function payload_fn_200(r32, r33, r34, r35, r36, arg6, r38, r39, arg9, r41, r42)
	local r1 = r36 + r38 - arg6
	local r4_1 = math.max(arg9 * r1 - 0.5 * upv1.Gravity * r1 * r1, r41)
	local r2 = r33.AssemblyLinearVelocity
	if r42 then
		r2 = r34 * r2:Dot(r34)
	end
	local r1_1 = r33.Position + r2 * (r38 - r39)
	local r2_1 = Vector3.yAxis * r4_1
	return r1_1 - r34 * (r32.GetTravel(r36 + r38) - r35) - r2_1
end

return payload_fn_200
end
builders.Sweep=function(context)
local upv1=context[1]
local upv2=context[2]
local upv3=context[3]
local function payload_fn_201(slide,hitboxes,shape,frame,direction,root,age,elapsed,first,last,delay,vertical,floor,project)
    local travel=slide.GetTravel(age)
    upv1.CFrame=frame
    local previous=upv2(slide,root,direction,travel,elapsed,age,first,delay,vertical,floor,project)
    if hitboxes.ContainsPoint(upv1,shape,previous) then return true end
    for index=upv3[19],4 do
        local point=upv2(slide,root,direction,travel,elapsed,age,first+(last-first)*index/4,delay,vertical,floor,project)
        if hitboxes.GetSegmentEnterAlpha(upv1,shape,previous,point)~=nil then return true end
        previous=point
    end
    return false
end

return payload_fn_201
end
builders.SlideThreat=function(context)
local upv1=context[1]
local upv2=context[2]
local upv3=context[3]
local upv4=context[4]
local function payload_fn_202(r13, r14, r15, r16, r17, r18, r19, r20, r21)
	if type(r17) ~= "number" then
		return false
	end
	local r50 = r13.Constants
	local r2 = math.max(upv1[31], r18 - r17 + r50.TotalMotionSeconds)
	local r8 = math.max
	local r7 = math.clamp
	local r3 = r8(0, r2 - r7(r20 or upv1[31], 0, 0.5))
	local r4 = math.max(0, r50.HitboxDelaySeconds - r2)
	local r5_1 = math.min
	local r6 = r50.HitboxDelaySeconds + r50.HitboxSeconds
	local r7_2 = r50.CounterHitGraceSeconds
	local r18_1, r17_1, r24, r26, r33, r5_4, r20_1, r25, r6_6, r45, r6_10, r17_4, r6_11, r23_2, r6_16, r6_15, r9_4, r6_14, r48, r34_1, r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r6_5, r6_7, r23_1, r9_3, r6_8
	if r7_2 then
		r18_1 = r5_1(r19, r6 + r7_2 - r2)
		if r18_1 < r4 then
			return false
		end
		r17_1 = r13.GetFlatForward(r15)
		if r17_1 then
			r24 = upv2(r14.SlideTackle)
			local r19_1 = upv3(r15.Parent)
			local r5_2 = r19_1 * Vector3.new(1, 0, 1)
			local r35, r32, r21_1, r22, r23, r27, r28
			if r5_2.Magnitude > 2 then
				r26 = r5_2.Unit or r17_1
				r33 = r19_1.Y
				r5_4 = math.min(upv1[31], r16.Position.Y - r15.Position.Y)
				local r6_3 = math.clamp
				r21 = r21 or 0
				r20_1 = r6_3(r21, 0, 0.6)
				r25 = r15.CFrame
				r35 = upv1[17]
				r32 = 0
				r21_1 = upv4
				r22 = r13
				r23 = r14
				r27 = r16
				r28 = r3
			else
				r26 = r17_1
				r33 = r19_1.Y
				r5_4 = math.min(upv1[31], r16.Position.Y - r15.Position.Y)
				local r6_1 = math.clamp
				if r21 then
					r20_1 = r6_1(r21, 0, 0.6)
					r25 = r15.CFrame
					r35 = upv1[17]
				else
					r20_1 = r6_1(0, 0, 0.6)
					r25 = r15.CFrame
					r35 = upv1[17]
				end
				r32 = 0
				r21_1 = upv4
				r22 = r13
				r23 = r14
				r27 = r16
				r28 = r3
			end
			local r29 = r2
			local r30 = r4
			local r31 = r18_1
			local r34 = r5_4
			if not r21_1(r22, r23, r24, r25, r26, r27, r28, r29, r30, r31, r32, r33, r34, r35) then
				if r20_1 > 0 then
					if upv4(r13, r14, r24, r25, r26, r16, r3, r2, r4, r18_1, r20_1, r33, r5_4, false) then
						return true
					end
					local r6_9 = r26.Dot
					if r6_9(r26, r17_1) < 0.99 then
						r6_6 = upv4
						r45 = 0
						if r6_6(r13, r14, r24, r25, r17_1, r16, r3, r2, r4, r18_1, r45, r33, r5_4, false) then
							return true
						end
						r6_10 = r50.StartupDashHandoffSeconds or r50.HitboxDelaySeconds
						if r6_10 + 0.05 < r3 then
							return false
						end
						r17_4 = Vector3.new
						r6_11 = (r16.Position - r15.Position) * r17_4(1, 0, upv1[19])
						if r6_11.Magnitude < upv1[46] then
							return false
						end
						r23_2 = r6_11.Unit
						r6_16 = r26.Dot
						if r6_16(r26, r23_2) < -0.5 then
							r6_15 = upv1[17]
							return r6_15
						end
						r9_4 = CFrame.lookAt
						r6_14 = r9_4(r15.Position, r15.Position + r23_2)
						r48 = true
						r34_1 = upv4
						r35_1 = r13
						r36 = r14
						r37 = r24
						r38 = r6_14
						r39 = r23_2
						r40 = r16
						r41 = r3
						r42 = r2
						r43 = r4
						r44 = r18_1
						r45_1 = r20_1
						r46 = r33
						r47 = r5_4
						return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
					end
					r6_10 = r50.StartupDashHandoffSeconds or r50.HitboxDelaySeconds
					if r6_10 + 0.05 < r3 then
						return false
					end
					r17_4 = Vector3.new
					r6_11 = (r16.Position - r15.Position) * r17_4(1, 0, upv1[19])
					if r6_11.Magnitude < upv1[46] then
						return false
					end
					r23_2 = r6_11.Unit
					r6_16 = r26.Dot
					if r6_16(r26, r23_2) < -0.5 then
						r6_15 = upv1[17]
						return r6_15
					end
					r9_4 = CFrame.lookAt
					r6_14 = r9_4(r15.Position, r15.Position + r23_2)
					r48 = true
					r34_1 = upv4
					r35_1 = r13
				else
					local r6_4 = r26.Dot
					if r6_4(r26, r17_1) < 0.99 then
						r6_6 = upv4
						r45 = 0
						if r6_6(r13, r14, r24, r25, r17_1, r16, r3, r2, r4, r18_1, r45, r33, r5_4, false) then
							return true
						end
						r6_10 = r50.StartupDashHandoffSeconds or r50.HitboxDelaySeconds
						if r6_10 + 0.05 < r3 then
							return false
						end
						r17_4 = Vector3.new
						r6_11 = (r16.Position - r15.Position) * r17_4(1, 0, upv1[19])
						if r6_11.Magnitude < upv1[46] then
							return false
						end
						r23_2 = r6_11.Unit
						r6_16 = r26.Dot
						if r6_16(r26, r23_2) < -0.5 then
							r6_15 = upv1[17]
							return r6_15
						end
						r9_4 = CFrame.lookAt
						r6_14 = r9_4(r15.Position, r15.Position + r23_2)
						r48 = true
						r34_1 = upv4
						r35_1 = r13
					else
						r6_5 = r50.StartupDashHandoffSeconds
						if r6_5 then
							if r6_5 + 0.05 < r3 then
								return false
							end
							local r17_2 = Vector3.new
							r6_7 = (r16.Position - r15.Position) * r17_2(1, 0, upv1[19])
							if r6_7.Magnitude < upv1[46] then
								return false
							end
							r23_1 = r6_7.Unit
							local r6_12 = r26.Dot
							if r6_12(r26, r23_1) < -0.5 then
								r6_15 = upv1[17]
								return r6_15
							end
							r9_3 = CFrame.lookAt
							r48 = true
							r34_1 = upv4
							r35_1 = r13
							r36 = r14
							r37 = r24
							r38 = r9_3(r15.Position, r15.Position + r23_1)
							r39 = r23_1
							r40 = r16
							r41 = r3
							r42 = r2
							r43 = r4
							r44 = r18_1
							r45_1 = r20_1
							r46 = r33
							r47 = r5_4
						else
							if r50.HitboxDelaySeconds + 0.05 < r3 then
								return false
							end
							local r17_3 = Vector3.new
							r6_8 = (r16.Position - r15.Position) * r17_3(1, 0, upv1[19])
							if r6_8.Magnitude < upv1[46] then
								return false
							end
							r23_2 = r6_8.Unit
							local r6_13 = r26.Dot
							if r6_13(r26, r23_2) < -0.5 then
								r6_15 = upv1[17]
								return r6_15
							end
							local r9_2 = CFrame.lookAt
							r6_14 = r9_2(r15.Position, r15.Position + r23_2)
							r48 = true
							r34_1 = upv4
							r35_1 = r13
							r36 = r14
							r37 = r24
							r38 = r6_14
							r39 = r23_2
							r40 = r16
							r41 = r3
							r42 = r2
							r43 = r4
							r44 = r18_1
							r45_1 = r20_1
							r46 = r33
							r47 = r5_4
						end
						return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
					end
				end
				r36 = r14
				r37 = r24
				r38 = r6_14
				r39 = r23_2
				r40 = r16
				r41 = r3
				r42 = r2
				r43 = r4
				r44 = r18_1
				r45_1 = r20_1
				r46 = r33
				r47 = r5_4
				return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
			end
			return true
		end
	else
		r18_1 = r5_1(r19, r6 + 0 - r2)
		if r18_1 < r4 then
			return false
		end
		r17_1 = r13.GetFlatForward(r15)
		if r17_1 then
			r24 = upv2(r14.SlideTackle)
			local r19_2 = upv3(r15.Parent)
			local r5_3 = r19_2 * Vector3.new(1, 0, 1)
			if r5_3.Magnitude > 2 then
				r26 = r5_3.Unit or r17_1
			else
				r26 = r17_1
			end
			r33 = r19_2.Y
			r5_4 = math.min(upv1[31], r16.Position.Y - r15.Position.Y)
			r20_1 = math.clamp(r21 or 0, 0, 0.6)
			r25 = r15.CFrame
			if not upv4(r13, r14, r24, r25, r26, r16, r3, r2, r4, r18_1, 0, r33, r5_4, upv1[17]) then
				if not (r20_1 > 0) then
					if r26:Dot(r17_1) < 0.99 then
						r6_6 = upv4
						r45 = 0
						if r6_6(r13, r14, r24, r25, r17_1, r16, r3, r2, r4, r18_1, r45, r33, r5_4, false) then
							return true
						end
						r6_10 = r50.StartupDashHandoffSeconds or r50.HitboxDelaySeconds
						if r6_10 + 0.05 < r3 then
							return false
						end
						r17_4 = Vector3.new
						r6_11 = (r16.Position - r15.Position) * r17_4(1, 0, upv1[19])
						if r6_11.Magnitude < upv1[46] then
							return false
						end
						r23_2 = r6_11.Unit
						r6_16 = r26.Dot
						if r6_16(r26, r23_2) < -0.5 then
							r6_15 = upv1[17]
							return r6_15
						end
						r9_4 = CFrame.lookAt
						r6_14 = r9_4(r15.Position, r15.Position + r23_2)
						r48 = true
						r34_1 = upv4
						r35_1 = r13
						r36 = r14
						r37 = r24
						r38 = r6_14
						r39 = r23_2
						r40 = r16
						r41 = r3
						r42 = r2
						r43 = r4
						r44 = r18_1
						r45_1 = r20_1
						r46 = r33
						r47 = r5_4
						return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
					end
					r6_5 = r50.StartupDashHandoffSeconds
					if r6_5 then
						if r6_5 + 0.05 < r3 then
							return false
						end
						r6_7 = (r16.Position - r15.Position) * Vector3.new(1, 0, upv1[19])
						if r6_7.Magnitude < upv1[46] then
							return false
						end
						r23_1 = r6_7.Unit
						if r26:Dot(r23_1) < -0.5 then
							r6_15 = upv1[17]
							return r6_15
						end
						r9_3 = CFrame.lookAt
						r48 = true
						r34_1 = upv4
						r35_1 = r13
						r36 = r14
						r37 = r24
						r38 = r9_3(r15.Position, r15.Position + r23_1)
						r39 = r23_1
						r40 = r16
						r41 = r3
						r42 = r2
						r43 = r4
						r44 = r18_1
						r45_1 = r20_1
						r46 = r33
						r47 = r5_4
						return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
					end
					if r50.HitboxDelaySeconds + 0.05 < r3 then
						return false
					end
					r6_8 = (r16.Position - r15.Position) * Vector3.new(1, 0, upv1[19])
					if r6_8.Magnitude < upv1[46] then
						return false
					end
					r23_2 = r6_8.Unit
					if r26:Dot(r23_2) < -0.5 then
						r6_15 = upv1[17]
						return r6_15
					end
					r6_14 = CFrame.lookAt(r15.Position, r15.Position + r23_2)
					r48 = true
					r34_1 = upv4
					r35_1 = r13
					r36 = r14
					r37 = r24
					r38 = r6_14
					r39 = r23_2
					r40 = r16
					r41 = r3
					r42 = r2
					r43 = r4
					r44 = r18_1
					r45_1 = r20_1
					r46 = r33
					r47 = r5_4
					return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
				end
				if not upv4(r13, r14, r24, r25, r26, r16, r3, r2, r4, r18_1, r20_1, r33, r5_4, false) then
					if r26:Dot(r17_1) < 0.99 then
						if upv4(r13, r14, r24, r25, r17_1, r16, r3, r2, r4, r18_1, 0, r33, r5_4, false) then
							return true
						end
						r6_10 = r50.StartupDashHandoffSeconds or r50.HitboxDelaySeconds
						if r6_10 + 0.05 < r3 then
							return false
						end
						r17_4 = Vector3.new
						r6_11 = (r16.Position - r15.Position) * r17_4(1, 0, upv1[19])
						if r6_11.Magnitude < upv1[46] then
							return false
						end
						r23_2 = r6_11.Unit
						r6_16 = r26.Dot
						if r6_16(r26, r23_2) < -0.5 then
							r6_15 = upv1[17]
							return r6_15
						end
						r9_4 = CFrame.lookAt
						r6_14 = r9_4(r15.Position, r15.Position + r23_2)
						r48 = true
						r34_1 = upv4
						r35_1 = r13
						r36 = r14
						r37 = r24
						r38 = r6_14
						r39 = r23_2
						r40 = r16
						r41 = r3
						r42 = r2
						r43 = r4
						r44 = r18_1
						r45_1 = r20_1
						r46 = r33
						r47 = r5_4
						return r34_1(r35_1, r36, r37, r38, r39, r40, r41, r42, r43, r44, r45_1, r46, r47, r48)
					end
					if (r50.StartupDashHandoffSeconds or r50.HitboxDelaySeconds) + 0.05 < r3 then
						return false
					end
					r6_11 = (r16.Position - r15.Position) * Vector3.new(1, 0, upv1[19])
					if r6_11.Magnitude < upv1[46] then
						return false
					end
					r23_2 = r6_11.Unit
					if r26:Dot(r23_2) < -0.5 then
						return upv1[17]
					end
					r6_14 = CFrame.lookAt(r15.Position, r15.Position + r23_2)
					return upv4(r13, r14, r24, r6_14, r23_2, r16, r3, r2, r4, r18_1, r20_1, r33, r5_4, true)
				end
			end
			return true
		end
	end
	return false
end

return payload_fn_202
end
builders.ChargeMinimum=function(context)
local upv1=context[1]
local upv2=context[2]
local function payload_fn_203(r17, r18, arg3)
	if arg3 ~= "Throw" then
		local r2 = upv1("Modules.Gameplay.MatchSettings")
		if r2 then
			if select(2, pcall(r2.IsGoalkeeperCharacter, r18)) == true then
				return r17.Constants.MinimumChargeSeconds
			end
		end
		local r2_1 = upv1("Modules.Actions.KickPowerups")
		if r2_1 then
			if upv2[19] < r2_1.GetMultiplier(r18) then
				return r17.Constants.MinimumChargeSeconds
			end
		end
		return r17.GetFullChargeSeconds(r17.Constants)
	end
	return r17.Constants.MinimumChargeSeconds
end

return payload_fn_203
end
builders.KickGeometry=function(context)
local upv1=context[1]
local upv2=context[2]
local upv3=context[3]
local upv4=context[4]
local function payload_fn_204(r31, r32, r33, r34, r35, arg6, r37, r38)
	local r7 = math.abs(arg6.CFrame.LookVector:Dot(r35))
	local r1_1 = math.sqrt(math.max(0, 1 - r7 * r7))
	upv1.Size = r32.Size + Vector3.new((r1_1 * r33.deep + r7 * r33.wide + upv2) * 2, r33.high - r33.low, (r7 * r33.deep + r1_1 * r33.wide + upv2) * 2)
	upv1.CFrameOffset = r32.CFrameOffset * CFrame.new(upv3[31], -(r33.high + r33.low) * 0.5, 0)
	upv4.CFrame = CFrame.lookAt(r34, r34 + r35)
	local r1_3 = r31.ContainsPoint(upv4, upv1, r37)
	if r1_3 then
		return r1_3
	end
	return r31.GetSegmentEnterAlpha(upv4, upv1, r37, r38) ~= nil
end

return payload_fn_204
end
builders.ChargeThreat=function(context)
local upv1=context[1]
local upv2=context[2]
local upv3=context[3]
local upv4=context[4]
local upv5=context[5]
local upv6=context[6]
local upv7=context[7]
local upv8=context[8]
local upv9=context[9]
local upv10=context[10]
local upv11=context[11]
local upv12=context[12]
local upv13=context[13]
local function payload_fn_205(r15, r16, r17, r18, r19)
	local r3 = upv1("Modules.Actions.KickCore")
	local r11 = upv2(r16)
	if r3 then
		if r11 then
			local r2 = upv3.dribbleCharges[r16]
			local r12, r10_2, r13, r18_1, r5_2, r6, r2_4, r2_6, r22, r6_3, r11_2, r13_3, r5_4, r21, r20, r25, r26, r23, r6_4, r2_9, r4_1, r10_4, r2_8
			if r2 then
				local r10, r2_3, r3_1, r6_1, r11_1, r13_1, r16_1, r18_2, r3_2, r2_7, r4, r10_3
				if r2.ended then
					if not r2.sawChargeOff then
						return false
					end
					if r2.ended then
						r12 = {
							startedAt = r18,
							finishedPresId = r2.finishedPresId or nil,
							finishedActionId = r2.finishedActionId or nil,
						}
						r12.ended = false
						r12.sawChargeOff = upv4[17]
						r12.fallback = true
						upv3.dribbleCharges[r16] = r12
						if r12.passType then
							if r12.passType ~= "Shot" then
								if r12.passType ~= "Throw" then
									return false
								end
							end
						end
						if r18 - r12.startedAt < upv4[152] then
							return upv4[17]
						end
						r10_2 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
						r13 = r18 + r10_2
						r18_1 = r12.startedAt
						r5_2 = r12.passType
						r6 = upv7
						if r13 < r18_1 + r6(r3, r16, r5_2) then
							r2_4 = upv4[17]
							return r2_4
						end
						r2_6 = upv8(r16) * upv9
						if r2_6.Magnitude > 24 then
							r2_6 = r2_6.Unit * 24
						end
						r22 = r11 + r2_6 * (upv10(r16) + r10_2)
						r6_3 = r17.AssemblyLinearVelocity * upv9
						r11_2 = (r17.Position - r22) * upv9
						r13_3 = r11_2.Magnitude
						r5_4 = math.max
						if upv4[95] + r6_3.Magnitude * r5_4(0.12, r10_2) < r13_3 then
							return false
						end
						r21 = upv12()
						r20 = r15.Kick
						r25 = r17.Position - r6_3 * upv11
						r26 = r17.Position + r6_3 * r10_2
						r23 = r12.aim
						if r11_2.Magnitude > 0.001 then
							r6_4 = r11_2.Unit
							if r6_4 then
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							else
								r10_4 = Vector3.new
								r2_8 = r10_4(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						else
							r10_4 = Vector3.new
							r2_8 = r10_4(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					else
						r12 = r2
						if r12.passType then
							if r12.passType ~= "Shot" then
								if r12.passType ~= "Throw" then
									return false
								end
							end
						end
						if r12.fallback then
							if r18 - r12.startedAt < upv4[152] then
								return upv4[17]
							end
						end
						r10 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
						if r18 + r10 < r12.startedAt + upv7(r3, r16, r12.passType) then
							r2_4 = upv4[17]
							return r2_4
						end
						r2_3 = upv8(r16) * upv9
						r3_1 = r2_3.Magnitude
						if r3_1 > 24 then
							r22 = r11 + r2_3.Unit * 24 * (upv10(r16) + r10)
							r6_1 = r17.AssemblyLinearVelocity * upv9
							r11_1 = (r17.Position - r22) * upv9
							r13_1 = r11_1.Magnitude
							r16_1 = upv4[95]
							r18_2 = r6_1.Magnitude
							r3_2 = 0.12
							r2_7 = math.max
							r4 = r10
						else
							r22 = r11 + r2_3 * (upv10(r16) + r10)
							r6_1 = r17.AssemblyLinearVelocity * upv9
							r11_1 = (r17.Position - r22) * upv9
							r13_1 = r11_1.Magnitude
							r16_1 = upv4[95]
							r18_2 = r6_1.Magnitude
							r3_2 = 0.12
							r2_7 = math.max
							r4 = r10
						end
						if r16_1 + r18_2 * r2_7(r3_2, r4) < r13_1 then
							return false
						end
						r21 = upv12()
						r20 = r15.Kick
						r25 = r17.Position - r6_1 * upv11
						r26 = r17.Position + r6_1 * r10
						r23 = r12.aim
						if r11_1.Magnitude > 0.001 then
							r6_4 = r11_1.Unit
							if r6_4 then
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							else
								r10_3 = Vector3.new
								r2_8 = r10_3(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						else
							r10_3 = Vector3.new
							r2_8 = r10_3(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					end
				elseif r2.ended then
					r12 = { startedAt = r18, finishedPresId = r2.finishedPresId or nil }
					local r2_1 = r2.finishedActionId
					r12.finishedActionId = r2_1 or nil
					r12.ended = false
					r12.sawChargeOff = upv4[17]
					r12.fallback = true
					upv3.dribbleCharges[r16] = r12
					if r12.passType then
						if r12.passType ~= "Shot" then
							if r12.passType ~= "Throw" then
								return false
							end
						end
					end
					if r18 - r12.startedAt < upv4[152] then
						return upv4[17]
					end
					r10_2 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
					r13 = r18 + r10_2
					r18_1 = r12.startedAt
					r5_2 = r12.passType
					r6 = upv7
					if r13 < r18_1 + r6(r3, r16, r5_2) then
						r2_4 = upv4[17]
						return r2_4
					end
					r2_6 = upv8(r16) * upv9
					if r2_6.Magnitude > 24 then
						r2_6 = r2_6.Unit * 24
					end
					r22 = r11 + r2_6 * (upv10(r16) + r10_2)
					r6_3 = r17.AssemblyLinearVelocity * upv9
					r11_2 = (r17.Position - r22) * upv9
					r13_3 = r11_2.Magnitude
					r5_4 = math.max
					if upv4[95] + r6_3.Magnitude * r5_4(0.12, r10_2) < r13_3 then
						return false
					end
					r21 = upv12()
					r20 = r15.Kick
					r25 = r17.Position - r6_3 * upv11
					r26 = r17.Position + r6_3 * r10_2
					r23 = r12.aim
					if r11_2.Magnitude > 0.001 then
						r6_4 = r11_2.Unit
						if r6_4 then
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						else
							r10_4 = Vector3.new
							r2_8 = r10_4(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					else
						r10_4 = Vector3.new
						r2_8 = r10_4(0, 0, -1)
						r6_4 = r2_8
						if r23 then
							if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
								return true
							end
							r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
							r4_1 = upv4[46]
							if math.abs(r2_9) < r4_1 then
								return false
							end
							r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
						end
					end
				else
					r12 = r2
					local r10_1, r2_5, r6_2, r13_2
					if r12.passType then
						if r12.passType ~= "Shot" then
							if r12.passType ~= "Throw" then
								return false
							end
							if r12.fallback then
								if r18 - r12.startedAt < upv4[152] then
									return upv4[17]
								end
								r10_1 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
								if r18 + r10_1 < r12.startedAt + upv7(r3, r16, r12.passType) then
									r2_4 = upv4[17]
									return r2_4
								end
								r2_5 = upv8(r16) * upv9
								if r2_5.Magnitude > 24 then
									r2_5 = r2_5.Unit * 24
								end
								r22 = r11 + r2_5 * (upv10(r16) + r10_1)
								r6_2 = r17.AssemblyLinearVelocity * upv9
								r11_2 = (r17.Position - r22) * upv9
								r13_2 = r11_2.Magnitude
								local r5_3 = math.max
								if upv4[95] + r6_2.Magnitude * r5_3(0.12, r10_1) < r13_2 then
									return false
								end
								r21 = upv12()
								r20 = r15.Kick
								r25 = r17.Position - r6_2 * upv11
								r26 = r17.Position + r6_2 * r10_1
								r23 = r12.aim
								if r11_2.Magnitude > 0.001 then
									r6_4 = r11_2.Unit
									if r6_4 then
										if r23 then
											if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
												return true
											end
											r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
											r4_1 = upv4[46]
											if math.abs(r2_9) < r4_1 then
												return false
											end
											r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
										end
									else
										r10_4 = Vector3.new
										r2_8 = r10_4(0, 0, -1)
										r6_4 = r2_8
										if r23 then
											if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
												return true
											end
											r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
											r4_1 = upv4[46]
											if math.abs(r2_9) < r4_1 then
												return false
											end
											r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
										end
									end
								else
									r10_4 = Vector3.new
									r2_8 = r10_4(0, 0, -1)
									r6_4 = r2_8
									if r23 then
										if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
											return true
										end
										r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
										r4_1 = upv4[46]
										if math.abs(r2_9) < r4_1 then
											return false
										end
										r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
									end
								end
							else
								r10 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
								if r18 + r10 < r12.startedAt + upv7(r3, r16, r12.passType) then
									r2_4 = upv4[17]
									return r2_4
								end
								r2_3 = upv8(r16) * upv9
								r3_1 = r2_3.Magnitude
								if r3_1 > 24 then
									r22 = r11 + r2_3.Unit * 24 * (upv10(r16) + r10)
									r6_1 = r17.AssemblyLinearVelocity * upv9
									r11_1 = (r17.Position - r22) * upv9
									r13_1 = r11_1.Magnitude
									r16_1 = upv4[95]
									r18_2 = r6_1.Magnitude
									r3_2 = 0.12
									r2_7 = math.max
									r4 = r10
								else
									r22 = r11 + r2_3 * (upv10(r16) + r10)
									r6_1 = r17.AssemblyLinearVelocity * upv9
									r11_1 = (r17.Position - r22) * upv9
									r13_1 = r11_1.Magnitude
									r16_1 = upv4[95]
									r18_2 = r6_1.Magnitude
									r3_2 = 0.12
									r2_7 = math.max
									r4 = r10
								end
								if r16_1 + r18_2 * r2_7(r3_2, r4) < r13_1 then
									return false
								end
								r21 = upv12()
								r20 = r15.Kick
								r25 = r17.Position - r6_1 * upv11
								r26 = r17.Position + r6_1 * r10
								r23 = r12.aim
								if r11_1.Magnitude > 0.001 then
									r6_4 = r11_1.Unit
									if r6_4 then
										if r23 then
											if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
												return true
											end
											r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
											r4_1 = upv4[46]
											if math.abs(r2_9) < r4_1 then
												return false
											end
											r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
										end
									else
										r10_3 = Vector3.new
										r2_8 = r10_3(0, 0, -1)
										r6_4 = r2_8
										if r23 then
											if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
												return true
											end
											r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
											r4_1 = upv4[46]
											if math.abs(r2_9) < r4_1 then
												return false
											end
											r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
										end
									end
								else
									r10_3 = Vector3.new
									r2_8 = r10_3(0, 0, -1)
									r6_4 = r2_8
									if r23 then
										if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
											return true
										end
										r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
										r4_1 = upv4[46]
										if math.abs(r2_9) < r4_1 then
											return false
										end
										r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
									end
								end
							end
						else
							if r12.fallback then
								if r18 - r12.startedAt < upv4[152] then
									return upv4[17]
								end
							end
							r10_2 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
							r13 = r18 + r10_2
							r18_1 = r12.startedAt
							r5_2 = r12.passType
							r6 = upv7
							if r13 < r18_1 + r6(r3, r16, r5_2) then
								r2_4 = upv4[17]
								return r2_4
							end
							r2_6 = upv8(r16) * upv9
							if r2_6.Magnitude > 24 then
								r2_6 = r2_6.Unit * 24
							end
							r22 = r11 + r2_6 * (upv10(r16) + r10_2)
							r6_3 = r17.AssemblyLinearVelocity * upv9
							r11_2 = (r17.Position - r22) * upv9
							r13_3 = r11_2.Magnitude
							r5_4 = math.max
							if upv4[95] + r6_3.Magnitude * r5_4(0.12, r10_2) < r13_3 then
								return false
							end
							r21 = upv12()
							r20 = r15.Kick
							r25 = r17.Position - r6_3 * upv11
							r26 = r17.Position + r6_3 * r10_2
							r23 = r12.aim
							if r11_2.Magnitude > 0.001 then
								r6_4 = r11_2.Unit
								if r6_4 then
									if r23 then
										if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
											return true
										end
										r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
										r4_1 = upv4[46]
										if math.abs(r2_9) < r4_1 then
											return false
										end
										r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
									end
								else
									r10_4 = Vector3.new
									r2_8 = r10_4(0, 0, -1)
									r6_4 = r2_8
									if r23 then
										if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
											return true
										end
										r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
										r4_1 = upv4[46]
										if math.abs(r2_9) < r4_1 then
											return false
										end
										r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
									end
								end
							else
								r10_4 = Vector3.new
								r2_8 = r10_4(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						end
					elseif r12.fallback then
						if r18 - r12.startedAt < upv4[152] then
							return upv4[17]
						end
						r10_1 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
						if r18 + r10_1 < r12.startedAt + upv7(r3, r16, r12.passType) then
							r2_4 = upv4[17]
							return r2_4
						end
						r2_5 = upv8(r16) * upv9
						if r2_5.Magnitude > 24 then
							r2_5 = r2_5.Unit * 24
						end
						r22 = r11 + r2_5 * (upv10(r16) + r10_1)
						r6_2 = r17.AssemblyLinearVelocity * upv9
						r11_2 = (r17.Position - r22) * upv9
						r13_2 = r11_2.Magnitude
						if upv4[95] + r6_2.Magnitude * math.max(0.12, r10_1) < r13_2 then
							return false
						end
						r21 = upv12()
						r20 = r15.Kick
						r25 = r17.Position - r6_2 * upv11
						r26 = r17.Position + r6_2 * r10_1
						r23 = r12.aim
						if r11_2.Magnitude > 0.001 then
							r6_4 = r11_2.Unit
							if r6_4 then
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							else
								r10_4 = Vector3.new
								r2_8 = r10_4(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						else
							r10_4 = Vector3.new
							r2_8 = r10_4(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					else
						r10 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
						if r18 + r10 < r12.startedAt + upv7(r3, r16, r12.passType) then
							r2_4 = upv4[17]
							return r2_4
						end
						r2_3 = upv8(r16) * upv9
						if r2_3.Magnitude > 24 then
							r22 = r11 + r2_3.Unit * 24 * (upv10(r16) + r10)
							r6_1 = r17.AssemblyLinearVelocity * upv9
							r11_1 = (r17.Position - r22) * upv9
							r13_1 = r11_1.Magnitude
							r16_1 = upv4[95]
							r18_2 = r6_1.Magnitude
							r3_2 = 0.12
							r2_7 = math.max
							r4 = r10
						else
							r22 = r11 + r2_3 * (upv10(r16) + r10)
							r6_1 = r17.AssemblyLinearVelocity * upv9
							r11_1 = (r17.Position - r22) * upv9
							r13_1 = r11_1.Magnitude
							r16_1 = upv4[95]
							r18_2 = r6_1.Magnitude
							r3_2 = 0.12
							r2_7 = math.max
							r4 = r10
						end
						if r16_1 + r18_2 * r2_7(r3_2, r4) < r13_1 then
							return false
						end
						r21 = upv12()
						r20 = r15.Kick
						r25 = r17.Position - r6_1 * upv11
						r26 = r17.Position + r6_1 * r10
						r23 = r12.aim
						if r11_1.Magnitude > 0.001 then
							r6_4 = r11_1.Unit
							if r6_4 then
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							else
								r10_3 = Vector3.new
								r2_8 = r10_3(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						else
							r2_8 = Vector3.new(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					end
				end
			else
				r12 = {
					startedAt = r18,
					finishedPresId = nil,
					finishedActionId = nil,
					ended = false,
					sawChargeOff = upv4[17],
					fallback = true,
				}
				upv3.dribbleCharges[r16] = r12
				if r12.passType then
					if r12.passType ~= "Shot" then
						if r12.passType ~= "Throw" then
							return false
						end
						if r12.fallback then
							if r18 - r12.startedAt < upv4[152] then
								return upv4[17]
							end
						end
						r10_2 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
						r13 = r18 + r10_2
						r18_1 = r12.startedAt
						r5_2 = r12.passType
						r6 = upv7
						if r13 < r18_1 + r6(r3, r16, r5_2) then
							r2_4 = upv4[17]
							return r2_4
						end
						r2_6 = upv8(r16) * upv9
						if r2_6.Magnitude > 24 then
							r2_6 = r2_6.Unit * 24
						end
						r22 = r11 + r2_6 * (upv10(r16) + r10_2)
						r6_3 = r17.AssemblyLinearVelocity * upv9
						r11_2 = (r17.Position - r22) * upv9
						r13_3 = r11_2.Magnitude
						r5_4 = math.max
						if upv4[95] + r6_3.Magnitude * r5_4(0.12, r10_2) < r13_3 then
							return false
						end
						r21 = upv12()
						r20 = r15.Kick
						r25 = r17.Position - r6_3 * upv11
						r26 = r17.Position + r6_3 * r10_2
						r23 = r12.aim
						if r11_2.Magnitude > 0.001 then
							r6_4 = r11_2.Unit
							if r6_4 then
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							else
								r10_4 = Vector3.new
								r2_8 = r10_4(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						else
							r10_4 = Vector3.new
							r2_8 = r10_4(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					else
						if r12.fallback then
							if r18 - r12.startedAt < upv4[152] then
								return upv4[17]
							end
						end
						r10_2 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
						r13 = r18 + r10_2
						r18_1 = r12.startedAt
						r5_2 = r12.passType
						r6 = upv7
						if r13 < r18_1 + r6(r3, r16, r5_2) then
							r2_4 = upv4[17]
							return r2_4
						end
						r2_6 = upv8(r16) * upv9
						if r2_6.Magnitude > 24 then
							r2_6 = r2_6.Unit * 24
						end
						r22 = r11 + r2_6 * (upv10(r16) + r10_2)
						r6_3 = r17.AssemblyLinearVelocity * upv9
						r11_2 = (r17.Position - r22) * upv9
						r13_3 = r11_2.Magnitude
						r5_4 = math.max
						if upv4[95] + r6_3.Magnitude * r5_4(0.12, r10_2) < r13_3 then
							return false
						end
						r21 = upv12()
						r20 = r15.Kick
						r25 = r17.Position - r6_3 * upv11
						r26 = r17.Position + r6_3 * r10_2
						r23 = r12.aim
						if r11_2.Magnitude > 0.001 then
							r6_4 = r11_2.Unit
							if r6_4 then
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							else
								r10_4 = Vector3.new
								r2_8 = r10_4(0, 0, -1)
								r6_4 = r2_8
								if r23 then
									if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
										return true
									end
									r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
									r4_1 = upv4[46]
									if math.abs(r2_9) < r4_1 then
										return false
									end
									r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
								end
							end
						else
							r10_4 = Vector3.new
							r2_8 = r10_4(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					end
				else
					if r12.fallback then
						if r18 - r12.startedAt < upv4[152] then
							return upv4[17]
						end
					end
					r10_2 = r19 * upv4[175] + 0.033333333333333333 + upv5 + upv6
					r13 = r18 + r10_2
					r18_1 = r12.startedAt
					if r13 < r18_1 + upv7(r3, r16, r12.passType) then
						return upv4[17]
					end
					r2_6 = upv8(r16) * upv9
					if r2_6.Magnitude > 24 then
						r2_6 = r2_6.Unit * 24
					end
					r22 = r11 + r2_6 * (upv10(r16) + r10_2)
					r6_3 = r17.AssemblyLinearVelocity * upv9
					r11_2 = (r17.Position - r22) * upv9
					r13_3 = r11_2.Magnitude
					if upv4[95] + r6_3.Magnitude * math.max(0.12, r10_2) < r13_3 then
						return false
					end
					r21 = upv12()
					r20 = r15.Kick
					r25 = r17.Position - r6_3 * upv11
					r26 = r17.Position + r6_3 * r10_2
					r23 = r12.aim
					if r11_2.Magnitude > 0.001 then
						r6_4 = r11_2.Unit
						if r6_4 then
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						else
							r10_4 = Vector3.new
							r2_8 = r10_4(0, 0, -1)
							r6_4 = r2_8
							if r23 then
								if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
									return true
								end
								r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
								r4_1 = upv4[46]
								if math.abs(r2_9) < r4_1 then
									return false
								end
								r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
							end
						end
					else
						r6_4 = Vector3.new(0, 0, -1)
						if r23 then
							if upv13(r15, r20, r21, r22, r23, r17, r25, r26) then
								return true
							end
							r2_9 = math.atan2(r23.Z * r6_4.X - r23.X * r6_4.Z, r23:Dot(r6_4))
							r4_1 = upv4[46]
							if math.abs(r2_9) < r4_1 then
								return false
							end
							r6_4 = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(r2_9, -upv4[27], 1.0471975511965976)) * r23
						end
					end
				end
			end
			return upv13(r15, r20, r21, r22, r6_4, r17, r25, r26)
		end
		return false
	end
	return false
end

return payload_fn_205
end
builders.ThreatEvent=function(context)
local upv1=context[1]
local upv2=context[2]
local upv3=context[3]
local upv4=context[4]
local upv5=context[5]
local upv6=context[6]
local upv7=context[7]
local upv8=context[8]
local function payload_fn_222(r26, r27)
	if upv1.Running then
		if upv2.AutoDribble then
			if typeof(r26) ~= "Instance" then
				return
			end
			if r26:IsA(upv3[97]) then
				if r26 ~= upv4() then
					if r27 ~= false then
						upv6[r26] = upv3[186]
						if upv7() then
							pcall(upv8, os.clock(), r26)
							return
						end
						return
					end
					local r1_1 = upv5.dribbleCharges[r26]
					if r1_1 then
						if r1_1.ended then
							r1_1.sawChargeOff = true
							return
						end
						if r1_1.fallback then
							local r8 = upv3[186]
							r1_1.ended = true
							r1_1.sawChargeOff = r8
							r1_1.fallback = nil
							return
						end
					end
					return
				end
				return
			end
			return
		end
		return
	end
end

return payload_fn_222
end
builders.Constants=(function()
-- Recovered indexed constants from prototype 94 of the preserved capture.
return function()
	local r6 = {
		7.75,
		0.3,
		"Warmup",
		"ActionSession",
		"GK Positioning Mode",
		4.5,
		"Snapline",
		"Finish",
		"function",
		0.18,
		"Press Range",
		"Client.Gameplay.Actions.Shoot",
		500,
		"Modules.Actions.CallForPass",
		"Auto",
		20,
		false,
		"Charge",
		1,
		"Pass",
		0.06,
		"RunService",
		"Legit",
		"Finesse Shot",
		0.1,
		"PlacedItemId",
		1.0471975511965976,
		0.4,
		"Modules.Actions.AssistedPass",
		"Silent Aim",
		0,
		"Client.Gameplay.ActorTeams",
		"Client.Gameplay.Actions.Dodge",
		"Slide",
		220,
		"table",
		"J",
		1.25,
		"Modules.Ball.VolleyLockOn",
		0.65,
		"HumanoidRootPart",
		"Client.Gameplay.Player.Sprint",
		1000,
		"Client.Gameplay.Actions.VolleyOpportunity",
		"AlignOrientation",
		0.001,
		"Modules.Items.ItemIds",
		"Practice",
		"Shot Aimbot",
		"Modules.Actions.Dodge",
		0.45,
		"Modules.Actions.ActionCommands",
		860,
		"Auto Press",
		"Modules.Actions.GoalkeeperDive",
		"Modules.Ball.Physics",
		"Modules.Actions.ActionRemoteProtocol",
		"Shot Placement",
		"Dribble",
		0.25,
		2,
		23,
		"Blatant",
		"Perfect Charge",
		255,
		"GK Dive Directions",
		"convert",
		"Modules.Gameplay.Controls",
		100,
		"Keeper Clear Aimbot",
		0.28,
		"Kick",
		"Client.Player.CharacterMotionSmoothing",
		"U",
		130,
		"Top Corner",
		140,
		"number",
		0.03,
		"Away From Keeper",
		90,
		"Modules.Items.HitScan",
		"Ball Magnet Range",
		55,
		70,
		179,
		0.05,
		"bicycle",
		"Ball Magnet",
		"Throw",
		"Toggle",
		"s",
		24,
		0.85,
		16,
		0.04,
		"Model",
		"Modules.Gameplay.HitboxSettings",
		50,
		1.2,
	}
	r6[101] = "Modules.Actions.ShotAimAssist"
	r6[102] = "Client.Gameplay.ItemUseState"
	r6[103] = "Modules.Actions.BicycleKick"
	r6[104] = "Modules.Characters.CharacterMotion"
	r6[105] = 0.0041666666666666666
	r6[106] = 80
	r6[107] = "Right"
	r6[108] = "Client.Player.MovementActivity"
	r6[109] = 0.35
	r6[110] = 10
	r6[111] = "Curve Shot"
	r6[112] = "Center"
	r6[113] = "Modules.Actions.Sprint"
	r6[114] = "Modules.Actions.KickCore"
	r6[115] = 0.003
	r6[116] = "B"
	r6[117] = "Flick Turns"
	r6[118] = "Fake"
	r6[119] = "Start"
	r6[120] = "Done"
	r6[121] = "Modules.Characters.CharacterControllers"
	r6[122] = "Modules.Ball.Ownership"
	r6[123] = 1.5
	r6[124] = "Auto Tackle As Goalkeeper"
	r6[125] = "Humanoid"
	r6[126] = "Auto Goalkeeper"
	r6[127] = "Volley"
	r6[128] = "Always"
	r6[129] = "Modules.Characters.Actors"
	r6[130] = "Client.Gameplay.PracticeSession"
	r6[131] = "Auto Volley FOV"
	r6[132] = "LB"
	r6[133] = "Modules.Actions.ActionChargeState"
	r6[134] = "Left"
	r6[135] = 110
	r6[136] = 0.005
	r6[137] = 0.95
	r6[138] = "Modules.Ball.Carry"
	r6[139] = 120
	r6[140] = 0.9
	r6[141] = 13
	r6[142] = "Modules.Actions.KickPowerups"
	r6[143] = "Vector3"
	r6[144] = "Goalkeeper"
	r6[145] = 15
	r6[146] = 0.66666666666666663
	r6[147] = "RemoteEvent"
	r6[148] = "AssistedPass"
	r6[149] = 2.5
	r6[150] = "Half Height"
	r6[151] = "Shot"
	r6[152] = 0.025
	r6[153] = 18
	r6[154] = 3
	r6[155] = "Auto Use Item"
	r6[156] = "Legit Mode"
	r6[157] = "Z"
	r6[158] = "GK Rush Out"
	r6[159] = "Planning"
	r6[160] = "Client.Gameplay.Actions.ChargePathPreview"
	r6[161] = "Modules.CurvedKicks"
	r6[162] = 400
	r6[163] = "Auto Wall Volley"
	r6[164] = 0.8
	r6[165] = "Modules.Actions.ActionMovement"
	r6[166] = "Client.Gameplay.Actions.Pass"
	r6[167] = 40
	r6[168] = 0.6
	r6[169] = "Camera"
	r6[170] = "core"
	r6[171] = "Tackle"
	r6[172] = "Lob Volley Finish"
	r6[173] = "string"
	r6[174] = 0.15
	r6[175] = 0.5
	r6[176] = 180
	r6[177] = "Modules.Items.HeldItems"
	r6[178] = "Config"
	r6[179] = 5
	r6[180] = "Team2"
	r6[181] = 0.12
	r6[182] = "Modules.Gameplay.CommandTime"
	r6[183] = 8
	r6[184] = "Circle"
	r6[185] = "Modules.Actions.SlideTackle"
	r6[186] = true
	r6[187] = "Lob Volley Trigger"
	r6[188] = "First Touch Lob"
	r6[189] = 0.7
	r6[190] = "RainbowFlick"
	r6[191] = "Client.Gameplay.Ball.Renderer"
	r6[192] = "Instance"
	r6[193] = "Modules.Characters.CombatHitboxes"
	r6[194] = "GK Miss Margin"
	r6[195] = "Release"
	r6[196] = 0.2
	r6[197] = "left"
	r6[198] = "N"
	r6[199] = 4
	r6[200] = 25
	return r6
end

end)()
builders.Action=(function()
return function(context)
local upv1=context[1]
local upv2=context[2]
local upv3=context[3]
local upv4=context[4]
local upv5=context[5]
local upv6=context[6]
local upv7=context[7]
local upv8=context[8]
local upv9=context[9]
local upv10=context[10]
local upv11=context[11]
local upv12=context[12]
local upv13=context[13]
local upv14=context[14]
local upv15=context[15]
local upv16=context[16]
local upv17=context[17]
local upv18=context[18]
local upv19=context[19]
local upv20=context[20]
local upv21=context[21]
local function payload_fn_220(r31, r32)
	local r2 = 163720926
	if upv1.dribbleShot then
		return false
	end
	local r4 = upv2
	local r21 = upv2("Modules.Gameplay.HitboxSettings")
	local r20 = upv2("Modules.Actions.SlideTackle")
	local r27 = upv2("Client.Gameplay.Actions.Dodge")
	local r9 = upv2("Modules.Actions.ActionChargeState")
	local r10 = upv2("Modules.Gameplay.Controls")
	local r14 = upv3()
	local r11 = upv4()
	if r21 then
		if r20 then
			if r27 then
				if r9 then
					if r10 then
						if r14 then
							if r11 then
								local r6 = r32:FindFirstChild(upv5[41])
								local r15 = r20.GetSlidingUntil(r32)
								upv6.Character = r32
								local r22 = r9.IsCharging(upv6)
								local r4_2 = upv2("Client.Gameplay.ActorTeams")
								local r5 = upv7()
								local r2_1 = bit32.bxor(r2, 3672681249)
								local r4_5, r4_8, r2_2, r7_15, r9_1, r2_3, r18, r16, r4_21, r4_4
								if r4_2 then
									local r4_3 = r4_2.GetCharacterTeamName(r32)
									local r7 = 3408778476 - r2_1
									if not r22 then
										local r7_7 = upv1.dribbleCharges[r32]
										if r7_7 then
											local r8_5 = r7_7.ended
											bit32.band(3672681249, r2_1)
											if r8_5 then
												r7_7.sawChargeOff = upv5[186]
											elseif r7_7.fallback then
												r7_7.ended = true
												r7_7.sawChargeOff = true
												r7_7.fallback = nil
											end
										end
									end
									local r7_6 = r32.Parent
									local r8_4 = not r7_6
									local r11_2, r10_2, r8_7, r4_9, r5_2, r7_12, r4_10, r11_6
									if r7_6 then
										r8_4 = not r6
										local r4_18
										if r6 then
											local r7_8 = upv8(r32)
											r8_4 = not r7_8
											if r7_8 then
												r8_4 = r32 == r11
												if r8_4 then
													if r8_4 then
														upv9[r32] = nil
														if not r32.Parent then
															upv1.dribbleCharges[r32] = nil
														end
														return upv5[17]
													end
													if not (r31 < upv10.dribble) then
														if not r27.IsDribbling() then
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_2 = upv1
																r10_2 = math.max
																r8_7 = upv14:GetNetworkPing()
																r4_9 = upv1.dribblePing
																r5_2 = r31 - upv1.dribblePingAt
																r7_12 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
																upv1.dribblePingAt = r31
																r4_10 = upv2(upv5[50])
																if r4_10 then
																	if r4_10.Constants then
																		r11_6 = r4_10.Constants.ActiveSeconds or 1
																	else
																		r11_6 = 1
																	end
																else
																	r11_6 = 1
																end
																r4_18 = math.clamp
																r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
													end
													return upv5[17]
												else
													if r15 then
														if not r5 then
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_2 = upv1
																r10_2 = math.max
																r8_7 = upv14:GetNetworkPing()
																r4_9 = upv1.dribblePing
																r5_2 = r31 - upv1.dribblePingAt
																r7_12 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
																upv1.dribblePingAt = r31
																r4_10 = upv2(upv5[50])
																if r4_10 then
																	if r4_10.Constants then
																		r11_6 = r4_10.Constants.ActiveSeconds or 1
																	else
																		r11_6 = 1
																	end
																else
																	r11_6 = 1
																end
																r4_18 = math.clamp
																r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														r8_4 = r5 ~= upv5[48]
														if r8_4 then
															r2_1 = bit32.bxor(bit32.bxor(r2_1, 3408778476), 3408778476)
															if r4_3 == r5 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_2 = upv1
																r10_2 = math.max
																r8_7 = upv14:GetNetworkPing()
																r4_9 = upv1.dribblePing
																r5_2 = r31 - upv1.dribblePingAt
																r7_12 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
																upv1.dribblePingAt = r31
																r4_10 = upv2(upv5[50])
																if r4_10 then
																	if r4_10.Constants then
																		r11_6 = r4_10.Constants.ActiveSeconds or 1
																	else
																		r11_6 = 1
																	end
																else
																	r11_6 = 1
																end
																r4_18 = math.clamp
																r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														if r8_4 then
															upv9[r32] = nil
															if not r32.Parent then
																upv1.dribbleCharges[r32] = nil
															end
															return upv5[17]
														end
													else
														r8_4 = not r22
														if not r22 then
															if r8_4 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_2 = upv1
																r10_2 = math.max
																r8_7 = upv14:GetNetworkPing()
																r4_9 = upv1.dribblePing
																r5_2 = r31 - upv1.dribblePingAt
																r7_12 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
																upv1.dribblePingAt = r31
																r4_10 = upv2(upv5[50])
																if r4_10 then
																	if r4_10.Constants then
																		r11_6 = r4_10.Constants.ActiveSeconds or 1
																	else
																		r11_6 = 1
																	end
																else
																	r11_6 = 1
																end
																r4_18 = math.clamp
																r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														if not r5 then
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_2 = upv1
																r10_2 = math.max
																r8_7 = upv14:GetNetworkPing()
																r4_9 = upv1.dribblePing
																r5_2 = r31 - upv1.dribblePingAt
																r7_12 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
																upv1.dribblePingAt = r31
																r4_10 = upv2(upv5[50])
																if r4_10 then
																	if r4_10.Constants then
																		r11_6 = r4_10.Constants.ActiveSeconds or 1
																	else
																		r11_6 = 1
																	end
																else
																	r11_6 = 1
																end
																r4_18 = math.clamp
																r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														r8_4 = r5 ~= upv5[48]
														if r8_4 then
															r2_1 = bit32.bxor(bit32.bxor(r2_1, 3408778476), 3408778476)
															if r4_3 == r5 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_2 = upv1
																r10_2 = math.max
																r8_7 = upv14:GetNetworkPing()
																r4_9 = upv1.dribblePing
																r5_2 = r31 - upv1.dribblePingAt
																r7_12 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
																upv1.dribblePingAt = r31
																r4_10 = upv2(upv5[50])
																if r4_10 then
																	if r4_10.Constants then
																		r11_6 = r4_10.Constants.ActiveSeconds or 1
																	else
																		r11_6 = 1
																	end
																else
																	r11_6 = 1
																end
																r4_18 = math.clamp
																r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														if r8_4 then
															upv9[r32] = nil
															if not r32.Parent then
																upv1.dribbleCharges[r32] = nil
															end
															return upv5[17]
														end
													end
													if r31 < upv10.dribble then
														return upv5[17]
													end
													if r27.IsDribbling() then
														return upv5[17]
													end
													if upv11() then
														if r10.GetCooldownRemaining("Dribble") > 0 then
															r4_5 = upv5[17]
															return r4_5
														end
														if not upv12.AutoDribbleAsGoalkeeper then
															if upv13() then
																r4_8 = upv5[17]
																return r4_8
															end
														end
														r11_2 = upv1
														r10_2 = math.max
														r8_7 = upv14:GetNetworkPing()
														r4_9 = upv1.dribblePing
														r5_2 = r31 - upv1.dribblePingAt
														r7_12 = upv5
														r2_2 = bit32.bxor(r2_1, 3672681249)
														r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
														upv1.dribblePingAt = r31
														r4_10 = upv2(upv5[50])
														if r4_10 then
															if r4_10.Constants then
																r11_6 = r4_10.Constants.ActiveSeconds or 1
															else
																r11_6 = 1
															end
														else
															r11_6 = 1
														end
														r4_18 = math.clamp
														r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
														r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
														r2_3 = bit32.bxor(r2_2, 3672681249)
														r18 = upv16(r32)
														r16 = upv17:GetServerTimeNow()
														if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
															if not r22 then
																return false
															end
															if not upv19(r21, r32, r14, r16, r7_15) then
																return false
															end
														end
														r4_21 = upv2(upv5[102])
														if r4_21 then
															if r4_21.AreBallControlsBlocked() then
																if upv10.unequip <= r31 then
																	upv10.unequip = r31 + 0.5
																	upv20(r4_21.RequestUnequip)
																end
																if r4_21.AreBallControlsBlocked() then
																	return false
																end
															end
														end
														upv10.dribble = r31 + 0.08
														upv21("Dribble", "Client.Gameplay.Actions.Dodge")
														return r27.IsDribbling()
													end
													r4_4 = upv5[17]
												end
											else
												if r8_4 then
													upv9[r32] = nil
													if not r32.Parent then
														upv1.dribbleCharges[r32] = nil
													end
													return upv5[17]
												end
												if r31 < upv10.dribble then
													return upv5[17]
												end
												if r27.IsDribbling() then
													return upv5[17]
												end
												if upv11() then
													if r10.GetCooldownRemaining("Dribble") > 0 then
														r4_5 = upv5[17]
														return r4_5
													end
													if not upv12.AutoDribbleAsGoalkeeper then
														if upv13() then
															r4_8 = upv5[17]
															return r4_8
														end
													end
													r11_2 = upv1
													r10_2 = math.max
													r8_7 = upv14:GetNetworkPing()
													r4_9 = upv1.dribblePing
													r5_2 = r31 - upv1.dribblePingAt
													r7_12 = upv5
													r2_2 = bit32.bxor(r2_1, 3672681249)
													r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
													upv1.dribblePingAt = r31
													r4_10 = upv2(upv5[50])
													if r4_10 then
														if r4_10.Constants then
															r11_6 = r4_10.Constants.ActiveSeconds or 1
														else
															r11_6 = 1
														end
													else
														r11_6 = 1
													end
													r4_18 = math.clamp
													r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
													r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
													r2_3 = bit32.bxor(r2_2, 3672681249)
													r18 = upv16(r32)
													r16 = upv17:GetServerTimeNow()
													if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
														if not r22 then
															return false
														end
														if not upv19(r21, r32, r14, r16, r7_15) then
															return false
														end
													end
													r4_21 = upv2(upv5[102])
													if r4_21 then
														if r4_21.AreBallControlsBlocked() then
															if upv10.unequip <= r31 then
																upv10.unequip = r31 + 0.5
																upv20(r4_21.RequestUnequip)
															end
															if r4_21.AreBallControlsBlocked() then
																return false
															end
														end
													end
													upv10.dribble = r31 + 0.08
													upv21("Dribble", "Client.Gameplay.Actions.Dodge")
													return r27.IsDribbling()
												end
												r4_4 = upv5[17]
											end
										else
											if r8_4 then
												upv9[r32] = nil
												if not r32.Parent then
													upv1.dribbleCharges[r32] = nil
												end
												return upv5[17]
											end
											if r31 < upv10.dribble then
												return upv5[17]
											end
											if r27.IsDribbling() then
												return upv5[17]
											end
											if upv11() then
												if r10.GetCooldownRemaining("Dribble") > 0 then
													r4_5 = upv5[17]
													return r4_5
												end
												if not upv12.AutoDribbleAsGoalkeeper then
													if upv13() then
														r4_8 = upv5[17]
														return r4_8
													end
												end
												r11_2 = upv1
												r10_2 = math.max
												r8_7 = upv14:GetNetworkPing()
												r4_9 = upv1.dribblePing
												r5_2 = r31 - upv1.dribblePingAt
												r7_12 = upv5
												r2_2 = bit32.bxor(r2_1, 3672681249)
												r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
												upv1.dribblePingAt = r31
												r4_10 = upv2(upv5[50])
												if r4_10 then
													if r4_10.Constants then
														r11_6 = r4_10.Constants.ActiveSeconds or 1
													else
														r11_6 = 1
													end
												else
													r11_6 = 1
												end
												r4_18 = math.clamp
												r7_15 = r4_18(upv1.dribblePing, 0, 0.6)
												r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
												r2_3 = bit32.bxor(r2_2, 3672681249)
												r18 = upv16(r32)
												r16 = upv17:GetServerTimeNow()
												if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
													if not r22 then
														return false
													end
													if not upv19(r21, r32, r14, r16, r7_15) then
														return false
													end
												end
												r4_21 = upv2(upv5[102])
												if r4_21 then
													if r4_21.AreBallControlsBlocked() then
														if upv10.unequip <= r31 then
															upv10.unequip = r31 + 0.5
															upv20(r4_21.RequestUnequip)
														end
														if r4_21.AreBallControlsBlocked() then
															return false
														end
													end
												end
												upv10.dribble = r31 + 0.08
												upv21("Dribble", "Client.Gameplay.Actions.Dodge")
												return r27.IsDribbling()
											end
											r4_4 = upv5[17]
										end
									else
										if r8_4 then
											upv9[r32] = nil
											if not r32.Parent then
												upv1.dribbleCharges[r32] = nil
											end
											return upv5[17]
										end
										if r31 < upv10.dribble then
											return upv5[17]
										end
										if r27.IsDribbling() then
											return upv5[17]
										end
										if upv11() then
											if r10.GetCooldownRemaining("Dribble") > 0 then
												r4_5 = upv5[17]
												return r4_5
											end
											if not upv12.AutoDribbleAsGoalkeeper then
												if upv13() then
													r4_8 = upv5[17]
													return r4_8
												end
											end
											r11_2 = upv1
											r10_2 = math.max
											r8_7 = upv14:GetNetworkPing()
											r4_9 = upv1.dribblePing
											r5_2 = r31 - upv1.dribblePingAt
											r7_12 = upv5
											r2_2 = bit32.bxor(r2_1, 3672681249)
											r11_2.dribblePing = r10_2(r8_7, r4_9 - r5_2 * r7_12[25])
											upv1.dribblePingAt = r31
											r4_10 = upv2(upv5[50])
											if r4_10 then
												if r4_10.Constants then
													r11_6 = r4_10.Constants.ActiveSeconds or 1
												else
													r11_6 = 1
												end
											else
												r11_6 = 1
											end
											r7_15 = math.clamp(upv1.dribblePing, 0, 0.6)
											r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_6 - 0.25, 0.35))
											r2_3 = bit32.bxor(r2_2, 3672681249)
											r18 = upv16(r32)
											r16 = upv17:GetServerTimeNow()
											if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
												if not r22 then
													return false
												end
												if not upv19(r21, r32, r14, r16, r7_15) then
													return false
												end
											end
											r4_21 = upv2(upv5[102])
											if r4_21 then
												if r4_21.AreBallControlsBlocked() then
													if upv10.unequip <= r31 then
														upv10.unequip = r31 + 0.5
														upv20(r4_21.RequestUnequip)
													end
													if r4_21.AreBallControlsBlocked() then
														return false
													end
												end
											end
											upv10.dribble = r31 + 0.08
											upv21("Dribble", "Client.Gameplay.Actions.Dodge")
											return r27.IsDribbling()
										end
										r4_4 = upv5[17]
									end
								else
									if not r22 then
										local r7_1 = upv1.dribbleCharges[r32]
										if r7_1 then
											local r8_1 = r7_1.ended
											bit32.band(3672681249, r2_1)
											if r8_1 then
												r7_1.sawChargeOff = upv5[186]
												local r7_4 = r32.Parent
												local r8_2 = not r7_4
												if r7_4 then
													r8_2 = not r6
													if r6 then
														local r7_9 = upv8(r32)
														r8_2 = not r7_9
														if r7_9 then
															r8_2 = r32 == r11
															if r8_2 then
																if r8_2 then
																	upv9[r32] = nil
																	if not r32.Parent then
																		upv1.dribbleCharges[r32] = nil
																	end
																	return upv5[17]
																end
															elseif r15 then
																if r5 then
																	r8_2 = r5 ~= upv5[48]
																	if r8_2 then
																		r2_1 = bit32.bxor(bit32.bxor(r2_1, 3408778476), 3408778476)
																		if r4_2 == r5 then
																			upv9[r32] = nil
																			if not r32.Parent then
																				upv1.dribbleCharges[r32] = nil
																			end
																			return upv5[17]
																		end
																	elseif r8_2 then
																		upv9[r32] = nil
																		if not r32.Parent then
																			upv1.dribbleCharges[r32] = nil
																		end
																		return upv5[17]
																	end
																end
															else
																r8_2 = not r22
																if r8_2 then
																	upv9[r32] = nil
																	if not r32.Parent then
																		upv1.dribbleCharges[r32] = nil
																	end
																	return upv5[17]
																end
															end
														elseif r8_2 then
															upv9[r32] = nil
															if not r32.Parent then
																upv1.dribbleCharges[r32] = nil
															end
															return upv5[17]
														end
													elseif r8_2 then
														upv9[r32] = nil
														if not r32.Parent then
															upv1.dribbleCharges[r32] = nil
														end
														return upv5[17]
													end
												elseif r8_2 then
													upv9[r32] = nil
													if not r32.Parent then
														upv1.dribbleCharges[r32] = nil
													end
													return upv5[17]
												end
												if r31 < upv10.dribble then
													return upv5[17]
												end
												if r27.IsDribbling() then
													return upv5[17]
												end
												if upv11() then
													if r10.GetCooldownRemaining("Dribble") > 0 then
														r4_5 = upv5[17]
														return r4_5
													end
													if not upv12.AutoDribbleAsGoalkeeper then
														if upv13() then
															r4_8 = upv5[17]
															return r4_8
														end
													end
													local r11_3 = upv1
													local r10_3 = math.max
													local r8_8 = upv14:GetNetworkPing()
													local r4_11 = upv1.dribblePing
													local r5_3 = r31 - upv1.dribblePingAt
													local r7_13 = upv5
													r2_2 = bit32.bxor(r2_1, 3672681249)
													r11_3.dribblePing = r10_3(r8_8, r4_11 - r5_3 * r7_13[25])
													upv1.dribblePingAt = r31
													local r4_12 = upv2(upv5[50])
													local r11_7
													if r4_12 then
														if r4_12.Constants then
															r11_7 = r4_12.Constants.ActiveSeconds or 1
														else
															r11_7 = 1
														end
													else
														r11_7 = 1
													end
													r7_15 = math.clamp(upv1.dribblePing, 0, 0.6)
													r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_7 - 0.25, 0.35))
													r2_3 = bit32.bxor(r2_2, 3672681249)
													r18 = upv16(r32)
													r16 = upv17:GetServerTimeNow()
													if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
														if not r22 then
															return false
														end
														if not upv19(r21, r32, r14, r16, r7_15) then
															return false
														end
													end
													r4_21 = upv2(upv5[102])
													if r4_21 then
														if r4_21.AreBallControlsBlocked() then
															if upv10.unequip <= r31 then
																upv10.unequip = r31 + 0.5
																upv20(r4_21.RequestUnequip)
															end
															if r4_21.AreBallControlsBlocked() then
																return false
															end
														end
													end
													upv10.dribble = r31 + 0.08
													upv21("Dribble", "Client.Gameplay.Actions.Dodge")
													return r27.IsDribbling()
												end
												r4_4 = upv5[17]
												return r4_4
											end
											if r7_1.fallback then
												r7_1.ended = true
												r7_1.sawChargeOff = true
												r7_1.fallback = nil
											end
											local r7_5 = r32.Parent
											local r8_3 = not r7_5
											if r7_5 then
												r8_3 = not r6
												if r6 then
													local r7_10 = upv8(r32)
													r8_3 = not r7_10
													if r7_10 then
														r8_3 = r32 == r11
														if r8_3 then
															if r8_3 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
														elseif r15 then
															if r5 then
																r8_3 = r5 ~= upv5[48]
																if r8_3 then
																	r2_1 = bit32.bxor(bit32.bxor(r2_1, 3408778476), 3408778476)
																	if r4_2 == r5 then
																		upv9[r32] = nil
																		if not r32.Parent then
																			upv1.dribbleCharges[r32] = nil
																		end
																		return upv5[17]
																	end
																elseif r8_3 then
																	upv9[r32] = nil
																	if not r32.Parent then
																		upv1.dribbleCharges[r32] = nil
																	end
																	return upv5[17]
																end
															end
														else
															r8_3 = not r22
															if r8_3 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
														end
													elseif r8_3 then
														upv9[r32] = nil
														if not r32.Parent then
															upv1.dribbleCharges[r32] = nil
														end
														return upv5[17]
													end
												elseif r8_3 then
													upv9[r32] = nil
													if not r32.Parent then
														upv1.dribbleCharges[r32] = nil
													end
													return upv5[17]
												end
											elseif r8_3 then
												upv9[r32] = nil
												if not r32.Parent then
													upv1.dribbleCharges[r32] = nil
												end
												return upv5[17]
											end
											if r31 < upv10.dribble then
												return upv5[17]
											end
											if r27.IsDribbling() then
												return upv5[17]
											end
											if upv11() then
												if r10.GetCooldownRemaining("Dribble") > 0 then
													r4_5 = upv5[17]
													return r4_5
												end
												if not upv12.AutoDribbleAsGoalkeeper then
													if upv13() then
														r4_8 = upv5[17]
														return r4_8
													end
												end
												local r11_4 = upv1
												local r10_4 = math.max
												local r8_9 = upv14:GetNetworkPing()
												local r4_13 = upv1.dribblePing
												local r5_4 = r31 - upv1.dribblePingAt
												local r7_14 = upv5
												r2_2 = bit32.bxor(r2_1, 3672681249)
												r11_4.dribblePing = r10_4(r8_9, r4_13 - r5_4 * r7_14[25])
												upv1.dribblePingAt = r31
												local r4_14 = upv2(upv5[50])
												local r11_8
												if r4_14 then
													if r4_14.Constants then
														r11_8 = r4_14.Constants.ActiveSeconds or 1
													else
														r11_8 = 1
													end
												else
													r11_8 = 1
												end
												r7_15 = math.clamp(upv1.dribblePing, 0, 0.6)
												r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_8 - 0.25, 0.35))
												r2_3 = bit32.bxor(r2_2, 3672681249)
												r18 = upv16(r32)
												r16 = upv17:GetServerTimeNow()
												if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
													if not r22 then
														return false
													end
													if not upv19(r21, r32, r14, r16, r7_15) then
														return false
													end
												end
												r4_21 = upv2(upv5[102])
												if r4_21 then
													if r4_21.AreBallControlsBlocked() then
														if upv10.unequip <= r31 then
															upv10.unequip = r31 + 0.5
															upv20(r4_21.RequestUnequip)
														end
														if r4_21.AreBallControlsBlocked() then
															return false
														end
													end
												end
												upv10.dribble = r31 + 0.08
												upv21("Dribble", "Client.Gameplay.Actions.Dodge")
												return r27.IsDribbling()
											end
											r4_4 = upv5[17]
											return r4_4
										end
									end
									local r7_2 = r32.Parent
									local r8 = not r7_2
									local r11_1, r10_1, r8_6, r4_6, r5_1, r7_11, r4_7, r11_5
									if r7_2 then
										r8 = not r6
										local r4_17, r4_16, r4_15
										if r6 then
											local r7_3 = upv8(r32)
											r8 = not r7_3
											if r7_3 then
												r8 = r32 == r11
												if r8 then
													if r8 then
														upv9[r32] = nil
														if not r32.Parent then
															upv1.dribbleCharges[r32] = nil
														end
														return upv5[17]
													end
													if r31 < upv10.dribble then
														return upv5[17]
													end
													if r27.IsDribbling() then
														return upv5[17]
													end
													if upv11() then
														if r10.GetCooldownRemaining("Dribble") > 0 then
															r4_5 = upv5[17]
															return r4_5
														end
														if not upv12.AutoDribbleAsGoalkeeper then
															if upv13() then
																r4_8 = upv5[17]
																return r4_8
															end
														end
														r11_1 = upv1
														r10_1 = math.max
														r8_6 = upv14:GetNetworkPing()
														r4_6 = upv1.dribblePing
														r5_1 = r31 - upv1.dribblePingAt
														r7_11 = upv5
														r2_2 = bit32.bxor(r2_1, 3672681249)
														r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
														upv1.dribblePingAt = r31
														r4_7 = upv2(upv5[50])
														if r4_7 then
															if r4_7.Constants then
																r11_5 = r4_7.Constants.ActiveSeconds
																r11_5 = r11_5 or 1
																r4_17 = math.clamp
																r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_16 = math.clamp
															r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
															r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
															r2_3 = bit32.bxor(r2_2, 3672681249)
															r18 = upv16(r32)
															r16 = upv17:GetServerTimeNow()
															if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																if not r22 then
																	return false
																end
																if not upv19(r21, r32, r14, r16, r7_15) then
																	return false
																end
															end
															r4_21 = upv2(upv5[102])
															if r4_21 then
																if r4_21.AreBallControlsBlocked() then
																	if upv10.unequip <= r31 then
																		upv10.unequip = r31 + 0.5
																		upv20(r4_21.RequestUnequip)
																	end
																	if r4_21.AreBallControlsBlocked() then
																		return false
																	end
																end
															end
															upv10.dribble = r31 + 0.08
															upv21("Dribble", "Client.Gameplay.Actions.Dodge")
															return r27.IsDribbling()
														end
														r4_15 = math.clamp
														r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
														r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
														r2_3 = bit32.bxor(r2_2, 3672681249)
														r18 = upv16(r32)
														r16 = upv17:GetServerTimeNow()
														if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
															if not r22 then
																return false
															end
															if not upv19(r21, r32, r14, r16, r7_15) then
																return false
															end
														end
														r4_21 = upv2(upv5[102])
														if r4_21 then
															if r4_21.AreBallControlsBlocked() then
																if upv10.unequip <= r31 then
																	upv10.unequip = r31 + 0.5
																	upv20(r4_21.RequestUnequip)
																end
																if r4_21.AreBallControlsBlocked() then
																	return false
																end
															end
														end
														upv10.dribble = r31 + 0.08
														upv21("Dribble", "Client.Gameplay.Actions.Dodge")
														return r27.IsDribbling()
													end
													r4_4 = upv5[17]
												else
													if r15 then
														if not r5 then
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_1 = upv1
																r10_1 = math.max
																r8_6 = upv14:GetNetworkPing()
																r4_6 = upv1.dribblePing
																r5_1 = r31 - upv1.dribblePingAt
																r7_11 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
																upv1.dribblePingAt = r31
																r4_7 = upv2(upv5[50])
																if r4_7 then
																	if r4_7.Constants then
																		r11_5 = r4_7.Constants.ActiveSeconds
																		r11_5 = r11_5 or 1
																		r4_17 = math.clamp
																		r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																		r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																		r2_3 = bit32.bxor(r2_2, 3672681249)
																		r18 = upv16(r32)
																		r16 = upv17:GetServerTimeNow()
																		if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																			if not r22 then
																				return false
																			end
																			if not upv19(r21, r32, r14, r16, r7_15) then
																				return false
																			end
																		end
																		r4_21 = upv2(upv5[102])
																		if r4_21 then
																			if r4_21.AreBallControlsBlocked() then
																				if upv10.unequip <= r31 then
																					upv10.unequip = r31 + 0.5
																					upv20(r4_21.RequestUnequip)
																				end
																				if r4_21.AreBallControlsBlocked() then
																					return false
																				end
																			end
																		end
																		upv10.dribble = r31 + 0.08
																		upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																		return r27.IsDribbling()
																	end
																	r4_16 = math.clamp
																	r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
																	r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																	r2_3 = bit32.bxor(r2_2, 3672681249)
																	r18 = upv16(r32)
																	r16 = upv17:GetServerTimeNow()
																	if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																		if not r22 then
																			return false
																		end
																		if not upv19(r21, r32, r14, r16, r7_15) then
																			return false
																		end
																	end
																	r4_21 = upv2(upv5[102])
																	if r4_21 then
																		if r4_21.AreBallControlsBlocked() then
																			if upv10.unequip <= r31 then
																				upv10.unequip = r31 + 0.5
																				upv20(r4_21.RequestUnequip)
																			end
																			if r4_21.AreBallControlsBlocked() then
																				return false
																			end
																		end
																	end
																	upv10.dribble = r31 + 0.08
																	upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																	return r27.IsDribbling()
																end
																r4_15 = math.clamp
																r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														r8 = r5 ~= upv5[48]
														if r8 then
															r2_1 = bit32.bxor(bit32.bxor(r2_1, 3408778476), 3408778476)
															if r4_2 == r5 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_1 = upv1
																r10_1 = math.max
																r8_6 = upv14:GetNetworkPing()
																r4_6 = upv1.dribblePing
																r5_1 = r31 - upv1.dribblePingAt
																r7_11 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
																upv1.dribblePingAt = r31
																r4_7 = upv2(upv5[50])
																if r4_7 then
																	if r4_7.Constants then
																		r11_5 = r4_7.Constants.ActiveSeconds
																		r11_5 = r11_5 or 1
																		r4_17 = math.clamp
																		r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																		r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																		r2_3 = bit32.bxor(r2_2, 3672681249)
																		r18 = upv16(r32)
																		r16 = upv17:GetServerTimeNow()
																		if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																			if not r22 then
																				return false
																			end
																			if not upv19(r21, r32, r14, r16, r7_15) then
																				return false
																			end
																		end
																		r4_21 = upv2(upv5[102])
																		if r4_21 then
																			if r4_21.AreBallControlsBlocked() then
																				if upv10.unequip <= r31 then
																					upv10.unequip = r31 + 0.5
																					upv20(r4_21.RequestUnequip)
																				end
																				if r4_21.AreBallControlsBlocked() then
																					return false
																				end
																			end
																		end
																		upv10.dribble = r31 + 0.08
																		upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																		return r27.IsDribbling()
																	end
																	r4_16 = math.clamp
																	r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
																	r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																	r2_3 = bit32.bxor(r2_2, 3672681249)
																	r18 = upv16(r32)
																	r16 = upv17:GetServerTimeNow()
																	if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																		if not r22 then
																			return false
																		end
																		if not upv19(r21, r32, r14, r16, r7_15) then
																			return false
																		end
																	end
																	r4_21 = upv2(upv5[102])
																	if r4_21 then
																		if r4_21.AreBallControlsBlocked() then
																			if upv10.unequip <= r31 then
																				upv10.unequip = r31 + 0.5
																				upv20(r4_21.RequestUnequip)
																			end
																			if r4_21.AreBallControlsBlocked() then
																				return false
																			end
																		end
																	end
																	upv10.dribble = r31 + 0.08
																	upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																	return r27.IsDribbling()
																end
																r4_15 = math.clamp
																r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														if r8 then
															upv9[r32] = nil
															if not r32.Parent then
																upv1.dribbleCharges[r32] = nil
															end
															return upv5[17]
														end
													else
														r8 = not r22
														if not r22 then
															if r8 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_1 = upv1
																r10_1 = math.max
																r8_6 = upv14:GetNetworkPing()
																r4_6 = upv1.dribblePing
																r5_1 = r31 - upv1.dribblePingAt
																r7_11 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
																upv1.dribblePingAt = r31
																r4_7 = upv2(upv5[50])
																if r4_7 then
																	if r4_7.Constants then
																		r11_5 = r4_7.Constants.ActiveSeconds
																		r11_5 = r11_5 or 1
																		r4_17 = math.clamp
																		r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																		r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																		r2_3 = bit32.bxor(r2_2, 3672681249)
																		r18 = upv16(r32)
																		r16 = upv17:GetServerTimeNow()
																		if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																			if not r22 then
																				return false
																			end
																			if not upv19(r21, r32, r14, r16, r7_15) then
																				return false
																			end
																		end
																		r4_21 = upv2(upv5[102])
																		if r4_21 then
																			if r4_21.AreBallControlsBlocked() then
																				if upv10.unequip <= r31 then
																					upv10.unequip = r31 + 0.5
																					upv20(r4_21.RequestUnequip)
																				end
																				if r4_21.AreBallControlsBlocked() then
																					return false
																				end
																			end
																		end
																		upv10.dribble = r31 + 0.08
																		upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																		return r27.IsDribbling()
																	end
																	r4_16 = math.clamp
																	r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
																	r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																	r2_3 = bit32.bxor(r2_2, 3672681249)
																	r18 = upv16(r32)
																	r16 = upv17:GetServerTimeNow()
																	if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																		if not r22 then
																			return false
																		end
																		if not upv19(r21, r32, r14, r16, r7_15) then
																			return false
																		end
																	end
																	r4_21 = upv2(upv5[102])
																	if r4_21 then
																		if r4_21.AreBallControlsBlocked() then
																			if upv10.unequip <= r31 then
																				upv10.unequip = r31 + 0.5
																				upv20(r4_21.RequestUnequip)
																			end
																			if r4_21.AreBallControlsBlocked() then
																				return false
																			end
																		end
																	end
																	upv10.dribble = r31 + 0.08
																	upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																	return r27.IsDribbling()
																end
																r4_15 = math.clamp
																r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														if not r5 then
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_1 = upv1
																r10_1 = math.max
																r8_6 = upv14:GetNetworkPing()
																r4_6 = upv1.dribblePing
																r5_1 = r31 - upv1.dribblePingAt
																r7_11 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
																upv1.dribblePingAt = r31
																r4_7 = upv2(upv5[50])
																if r4_7 then
																	if r4_7.Constants then
																		r11_5 = r4_7.Constants.ActiveSeconds
																		r11_5 = r11_5 or 1
																		r4_17 = math.clamp
																		r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																		r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																		r2_3 = bit32.bxor(r2_2, 3672681249)
																		r18 = upv16(r32)
																		r16 = upv17:GetServerTimeNow()
																		if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																			if not r22 then
																				return false
																			end
																			if not upv19(r21, r32, r14, r16, r7_15) then
																				return false
																			end
																		end
																		r4_21 = upv2(upv5[102])
																		if r4_21 then
																			if r4_21.AreBallControlsBlocked() then
																				if upv10.unequip <= r31 then
																					upv10.unequip = r31 + 0.5
																					upv20(r4_21.RequestUnequip)
																				end
																				if r4_21.AreBallControlsBlocked() then
																					return false
																				end
																			end
																		end
																		upv10.dribble = r31 + 0.08
																		upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																		return r27.IsDribbling()
																	end
																	r4_16 = math.clamp
																	r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
																	r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																	r2_3 = bit32.bxor(r2_2, 3672681249)
																	r18 = upv16(r32)
																	r16 = upv17:GetServerTimeNow()
																	if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																		if not r22 then
																			return false
																		end
																		if not upv19(r21, r32, r14, r16, r7_15) then
																			return false
																		end
																	end
																	r4_21 = upv2(upv5[102])
																	if r4_21 then
																		if r4_21.AreBallControlsBlocked() then
																			if upv10.unequip <= r31 then
																				upv10.unequip = r31 + 0.5
																				upv20(r4_21.RequestUnequip)
																			end
																			if r4_21.AreBallControlsBlocked() then
																				return false
																			end
																		end
																	end
																	upv10.dribble = r31 + 0.08
																	upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																	return r27.IsDribbling()
																end
																r4_15 = math.clamp
																r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														r8 = r5 ~= upv5[48]
														if r8 then
															r2_1 = bit32.bxor(bit32.bxor(r2_1, 3408778476), 3408778476)
															if r4_2 == r5 then
																upv9[r32] = nil
																if not r32.Parent then
																	upv1.dribbleCharges[r32] = nil
																end
																return upv5[17]
															end
															if r31 < upv10.dribble then
																return upv5[17]
															end
															if r27.IsDribbling() then
																return upv5[17]
															end
															if upv11() then
																if r10.GetCooldownRemaining("Dribble") > 0 then
																	r4_5 = upv5[17]
																	return r4_5
																end
																if not upv12.AutoDribbleAsGoalkeeper then
																	if upv13() then
																		r4_8 = upv5[17]
																		return r4_8
																	end
																end
																r11_1 = upv1
																r10_1 = math.max
																r8_6 = upv14:GetNetworkPing()
																r4_6 = upv1.dribblePing
																r5_1 = r31 - upv1.dribblePingAt
																r7_11 = upv5
																r2_2 = bit32.bxor(r2_1, 3672681249)
																r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
																upv1.dribblePingAt = r31
																r4_7 = upv2(upv5[50])
																if r4_7 then
																	if r4_7.Constants then
																		r11_5 = r4_7.Constants.ActiveSeconds
																		r11_5 = r11_5 or 1
																		r4_17 = math.clamp
																		r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																		r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																		r2_3 = bit32.bxor(r2_2, 3672681249)
																		r18 = upv16(r32)
																		r16 = upv17:GetServerTimeNow()
																		if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																			if not r22 then
																				return false
																			end
																			if not upv19(r21, r32, r14, r16, r7_15) then
																				return false
																			end
																		end
																		r4_21 = upv2(upv5[102])
																		if r4_21 then
																			if r4_21.AreBallControlsBlocked() then
																				if upv10.unequip <= r31 then
																					upv10.unequip = r31 + 0.5
																					upv20(r4_21.RequestUnequip)
																				end
																				if r4_21.AreBallControlsBlocked() then
																					return false
																				end
																			end
																		end
																		upv10.dribble = r31 + 0.08
																		upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																		return r27.IsDribbling()
																	end
																	r4_16 = math.clamp
																	r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
																	r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																	r2_3 = bit32.bxor(r2_2, 3672681249)
																	r18 = upv16(r32)
																	r16 = upv17:GetServerTimeNow()
																	if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																		if not r22 then
																			return false
																		end
																		if not upv19(r21, r32, r14, r16, r7_15) then
																			return false
																		end
																	end
																	r4_21 = upv2(upv5[102])
																	if r4_21 then
																		if r4_21.AreBallControlsBlocked() then
																			if upv10.unequip <= r31 then
																				upv10.unequip = r31 + 0.5
																				upv20(r4_21.RequestUnequip)
																			end
																			if r4_21.AreBallControlsBlocked() then
																				return false
																			end
																		end
																	end
																	upv10.dribble = r31 + 0.08
																	upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																	return r27.IsDribbling()
																end
																r4_15 = math.clamp
																r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_4 = upv5[17]
															return r4_4
														end
														if r8 then
															upv9[r32] = nil
															if not r32.Parent then
																upv1.dribbleCharges[r32] = nil
															end
															return upv5[17]
														end
													end
													if r31 < upv10.dribble then
														return upv5[17]
													end
													if r27.IsDribbling() then
														return upv5[17]
													end
													if upv11() then
														if r10.GetCooldownRemaining("Dribble") > 0 then
															r4_5 = upv5[17]
															return r4_5
														end
														if not upv12.AutoDribbleAsGoalkeeper then
															if upv13() then
																r4_8 = upv5[17]
																return r4_8
															end
														end
														r11_1 = upv1
														r10_1 = math.max
														r8_6 = upv14:GetNetworkPing()
														r4_6 = upv1.dribblePing
														r5_1 = r31 - upv1.dribblePingAt
														r7_11 = upv5
														r2_2 = bit32.bxor(r2_1, 3672681249)
														r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
														upv1.dribblePingAt = r31
														r4_7 = upv2(upv5[50])
														if r4_7 then
															if r4_7.Constants then
																r11_5 = r4_7.Constants.ActiveSeconds
																r11_5 = r11_5 or 1
																r4_17 = math.clamp
																r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
																r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
																r2_3 = bit32.bxor(r2_2, 3672681249)
																r18 = upv16(r32)
																r16 = upv17:GetServerTimeNow()
																if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																	if not r22 then
																		return false
																	end
																	if not upv19(r21, r32, r14, r16, r7_15) then
																		return false
																	end
																end
																r4_21 = upv2(upv5[102])
																if r4_21 then
																	if r4_21.AreBallControlsBlocked() then
																		if upv10.unequip <= r31 then
																			upv10.unequip = r31 + 0.5
																			upv20(r4_21.RequestUnequip)
																		end
																		if r4_21.AreBallControlsBlocked() then
																			return false
																		end
																	end
																end
																upv10.dribble = r31 + 0.08
																upv21("Dribble", "Client.Gameplay.Actions.Dodge")
																return r27.IsDribbling()
															end
															r4_16 = math.clamp
															r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
															r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
															r2_3 = bit32.bxor(r2_2, 3672681249)
															r18 = upv16(r32)
															r16 = upv17:GetServerTimeNow()
															if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																if not r22 then
																	return false
																end
																if not upv19(r21, r32, r14, r16, r7_15) then
																	return false
																end
															end
															r4_21 = upv2(upv5[102])
															if r4_21 then
																if r4_21.AreBallControlsBlocked() then
																	if upv10.unequip <= r31 then
																		upv10.unequip = r31 + 0.5
																		upv20(r4_21.RequestUnequip)
																	end
																	if r4_21.AreBallControlsBlocked() then
																		return false
																	end
																end
															end
															upv10.dribble = r31 + 0.08
															upv21("Dribble", "Client.Gameplay.Actions.Dodge")
															return r27.IsDribbling()
														end
														r4_15 = math.clamp
														r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
														r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
														r2_3 = bit32.bxor(r2_2, 3672681249)
														r18 = upv16(r32)
														r16 = upv17:GetServerTimeNow()
														if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
															if not r22 then
																return false
															end
															if not upv19(r21, r32, r14, r16, r7_15) then
																return false
															end
														end
														r4_21 = upv2(upv5[102])
														if r4_21 then
															if r4_21.AreBallControlsBlocked() then
																if upv10.unequip <= r31 then
																	upv10.unequip = r31 + 0.5
																	upv20(r4_21.RequestUnequip)
																end
																if r4_21.AreBallControlsBlocked() then
																	return false
																end
															end
														end
														upv10.dribble = r31 + 0.08
														upv21("Dribble", "Client.Gameplay.Actions.Dodge")
														return r27.IsDribbling()
													end
													r4_4 = upv5[17]
												end
											else
												if r8 then
													upv9[r32] = nil
													if not r32.Parent then
														upv1.dribbleCharges[r32] = nil
													end
													return upv5[17]
												end
												if r31 < upv10.dribble then
													return upv5[17]
												end
												if r27.IsDribbling() then
													return upv5[17]
												end
												if upv11() then
													if r10.GetCooldownRemaining("Dribble") > 0 then
														r4_5 = upv5[17]
														return r4_5
													end
													if not upv12.AutoDribbleAsGoalkeeper then
														if upv13() then
															r4_8 = upv5[17]
															return r4_8
														end
													end
													r11_1 = upv1
													r10_1 = math.max
													r8_6 = upv14:GetNetworkPing()
													r4_6 = upv1.dribblePing
													r5_1 = r31 - upv1.dribblePingAt
													r7_11 = upv5
													r2_2 = bit32.bxor(r2_1, 3672681249)
													r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
													upv1.dribblePingAt = r31
													r4_7 = upv2(upv5[50])
													if r4_7 then
														if r4_7.Constants then
															r11_5 = r4_7.Constants.ActiveSeconds
															r11_5 = r11_5 or 1
															r4_17 = math.clamp
															r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
															r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
															r2_3 = bit32.bxor(r2_2, 3672681249)
															r18 = upv16(r32)
															r16 = upv17:GetServerTimeNow()
															if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
																if not r22 then
																	return false
																end
																if not upv19(r21, r32, r14, r16, r7_15) then
																	return false
																end
															end
															r4_21 = upv2(upv5[102])
															if r4_21 then
																if r4_21.AreBallControlsBlocked() then
																	if upv10.unequip <= r31 then
																		upv10.unequip = r31 + 0.5
																		upv20(r4_21.RequestUnequip)
																	end
																	if r4_21.AreBallControlsBlocked() then
																		return false
																	end
																end
															end
															upv10.dribble = r31 + 0.08
															upv21("Dribble", "Client.Gameplay.Actions.Dodge")
															return r27.IsDribbling()
														end
														r4_16 = math.clamp
														r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
														r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
														r2_3 = bit32.bxor(r2_2, 3672681249)
														r18 = upv16(r32)
														r16 = upv17:GetServerTimeNow()
														if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
															if not r22 then
																return false
															end
															if not upv19(r21, r32, r14, r16, r7_15) then
																return false
															end
														end
														r4_21 = upv2(upv5[102])
														if r4_21 then
															if r4_21.AreBallControlsBlocked() then
																if upv10.unequip <= r31 then
																	upv10.unequip = r31 + 0.5
																	upv20(r4_21.RequestUnequip)
																end
																if r4_21.AreBallControlsBlocked() then
																	return false
																end
															end
														end
														upv10.dribble = r31 + 0.08
														upv21("Dribble", "Client.Gameplay.Actions.Dodge")
														return r27.IsDribbling()
													end
													r4_15 = math.clamp
													r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
													r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
													r2_3 = bit32.bxor(r2_2, 3672681249)
													r18 = upv16(r32)
													r16 = upv17:GetServerTimeNow()
													if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
														if not r22 then
															return false
														end
														if not upv19(r21, r32, r14, r16, r7_15) then
															return false
														end
													end
													r4_21 = upv2(upv5[102])
													if r4_21 then
														if r4_21.AreBallControlsBlocked() then
															if upv10.unequip <= r31 then
																upv10.unequip = r31 + 0.5
																upv20(r4_21.RequestUnequip)
															end
															if r4_21.AreBallControlsBlocked() then
																return false
															end
														end
													end
													upv10.dribble = r31 + 0.08
													upv21("Dribble", "Client.Gameplay.Actions.Dodge")
													return r27.IsDribbling()
												end
												r4_4 = upv5[17]
											end
										else
											if r8 then
												upv9[r32] = nil
												if not r32.Parent then
													upv1.dribbleCharges[r32] = nil
												end
												return upv5[17]
											end
											if r31 < upv10.dribble then
												return upv5[17]
											end
											if r27.IsDribbling() then
												return upv5[17]
											end
											if upv11() then
												if r10.GetCooldownRemaining("Dribble") > 0 then
													r4_5 = upv5[17]
													return r4_5
												end
												if not upv12.AutoDribbleAsGoalkeeper then
													if upv13() then
														r4_8 = upv5[17]
														return r4_8
													end
												end
												r11_1 = upv1
												r10_1 = math.max
												r8_6 = upv14:GetNetworkPing()
												r4_6 = upv1.dribblePing
												r5_1 = r31 - upv1.dribblePingAt
												r7_11 = upv5
												r2_2 = bit32.bxor(r2_1, 3672681249)
												r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
												upv1.dribblePingAt = r31
												r4_7 = upv2(upv5[50])
												if r4_7 then
													if r4_7.Constants then
														r11_5 = r4_7.Constants.ActiveSeconds
														r11_5 = r11_5 or 1
														r4_17 = math.clamp
														r7_15 = r4_17(upv1.dribblePing, 0, 0.6)
														r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
														r2_3 = bit32.bxor(r2_2, 3672681249)
														r18 = upv16(r32)
														r16 = upv17:GetServerTimeNow()
														if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
															if not r22 then
																return false
															end
															if not upv19(r21, r32, r14, r16, r7_15) then
																return false
															end
														end
														r4_21 = upv2(upv5[102])
														if r4_21 then
															if r4_21.AreBallControlsBlocked() then
																if upv10.unequip <= r31 then
																	upv10.unequip = r31 + 0.5
																	upv20(r4_21.RequestUnequip)
																end
																if r4_21.AreBallControlsBlocked() then
																	return false
																end
															end
														end
														upv10.dribble = r31 + 0.08
														upv21("Dribble", "Client.Gameplay.Actions.Dodge")
														return r27.IsDribbling()
													end
													r4_16 = math.clamp
													r7_15 = r4_16(upv1.dribblePing, 0, 0.6)
													r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
													r2_3 = bit32.bxor(r2_2, 3672681249)
													r18 = upv16(r32)
													r16 = upv17:GetServerTimeNow()
													if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
														if not r22 then
															return false
														end
														if not upv19(r21, r32, r14, r16, r7_15) then
															return false
														end
													end
													r4_21 = upv2(upv5[102])
													if r4_21 then
														if r4_21.AreBallControlsBlocked() then
															if upv10.unequip <= r31 then
																upv10.unequip = r31 + 0.5
																upv20(r4_21.RequestUnequip)
															end
															if r4_21.AreBallControlsBlocked() then
																return false
															end
														end
													end
													upv10.dribble = r31 + 0.08
													upv21("Dribble", "Client.Gameplay.Actions.Dodge")
													return r27.IsDribbling()
												end
												r4_15 = math.clamp
												r7_15 = r4_15(upv1.dribblePing, 0, 0.6)
												r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
												r2_3 = bit32.bxor(r2_2, 3672681249)
												r18 = upv16(r32)
												r16 = upv17:GetServerTimeNow()
												if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
													if not r22 then
														return false
													end
													if not upv19(r21, r32, r14, r16, r7_15) then
														return false
													end
												end
												r4_21 = upv2(upv5[102])
												if r4_21 then
													if r4_21.AreBallControlsBlocked() then
														if upv10.unequip <= r31 then
															upv10.unequip = r31 + 0.5
															upv20(r4_21.RequestUnequip)
														end
														if r4_21.AreBallControlsBlocked() then
															return false
														end
													end
												end
												upv10.dribble = r31 + 0.08
												upv21("Dribble", "Client.Gameplay.Actions.Dodge")
												return r27.IsDribbling()
											end
											r4_4 = upv5[17]
										end
									else
										if r8 then
											upv9[r32] = nil
											if not r32.Parent then
												upv1.dribbleCharges[r32] = nil
											end
											return upv5[17]
										end
										if r31 < upv10.dribble then
											return upv5[17]
										end
										if r27.IsDribbling() then
											return upv5[17]
										end
										if upv11() then
											if r10.GetCooldownRemaining("Dribble") > 0 then
												return upv5[17]
											end
											if not upv12.AutoDribbleAsGoalkeeper then
												if upv13() then
													return upv5[17]
												end
											end
											r11_1 = upv1
											r10_1 = math.max
											r8_6 = upv14:GetNetworkPing()
											r4_6 = upv1.dribblePing
											r5_1 = r31 - upv1.dribblePingAt
											r7_11 = upv5
											r2_2 = bit32.bxor(r2_1, 3672681249)
											r11_1.dribblePing = r10_1(r8_6, r4_6 - r5_1 * r7_11[25])
											upv1.dribblePingAt = r31
											r4_7 = upv2(upv5[50])
											if r4_7 then
												if r4_7.Constants then
													r11_5 = r4_7.Constants.ActiveSeconds
													r11_5 = r11_5 or 1
													r7_15 = math.clamp(upv1.dribblePing, 0, 0.6)
													r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(r11_5 - 0.25, 0.35))
													r2_3 = bit32.bxor(r2_2, 3672681249)
													r18 = upv16(r32)
													r16 = upv17:GetServerTimeNow()
													if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
														if not r22 then
															return false
														end
														if not upv19(r21, r32, r14, r16, r7_15) then
															return false
														end
													end
													r4_21 = upv2(upv5[102])
													if r4_21 then
														if r4_21.AreBallControlsBlocked() then
															if upv10.unequip <= r31 then
																upv10.unequip = r31 + 0.5
																upv20(r4_21.RequestUnequip)
															end
															if r4_21.AreBallControlsBlocked() then
																return false
															end
														end
													end
													upv10.dribble = r31 + 0.08
													upv21("Dribble", "Client.Gameplay.Actions.Dodge")
													return r27.IsDribbling()
												end
												r7_15 = math.clamp(upv1.dribblePing, 0, 0.6)
												r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
												r2_3 = bit32.bxor(r2_2, 3672681249)
												r18 = upv16(r32)
												r16 = upv17:GetServerTimeNow()
												if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
													if not r22 then
														return false
													end
													if not upv19(r21, r32, r14, r16, r7_15) then
														return false
													end
												end
												r4_21 = upv2(upv5[102])
												if r4_21 then
													if r4_21.AreBallControlsBlocked() then
														if upv10.unequip <= r31 then
															upv10.unequip = r31 + 0.5
															upv20(r4_21.RequestUnequip)
														end
														if r4_21.AreBallControlsBlocked() then
															return false
														end
													end
												end
												upv10.dribble = r31 + 0.08
												upv21("Dribble", "Client.Gameplay.Actions.Dodge")
												return r27.IsDribbling()
											end
											r7_15 = math.clamp(upv1.dribblePing, 0, 0.6)
											r9_1 = math.clamp(r7_15 + upv15 + 0.06, 0.03, math.max(0.75, 0.35))
											r2_3 = bit32.bxor(r2_2, 3672681249)
											r18 = upv16(r32)
											r16 = upv17:GetServerTimeNow()
											if not upv18(r20, r21, r6, r14, r15, r16, r9_1, r18, r18 + r7_15) then
												if not r22 then
													return false
												end
												if not upv19(r21, r32, r14, r16, r7_15) then
													return false
												end
											end
											r4_21 = upv2(upv5[102])
											if r4_21 then
												if r4_21.AreBallControlsBlocked() then
													if upv10.unequip <= r31 then
														upv10.unequip = r31 + 0.5
														upv20(r4_21.RequestUnequip)
													end
													if r4_21.AreBallControlsBlocked() then
														return false
													end
												end
											end
											upv10.dribble = r31 + 0.08
											upv21("Dribble", "Client.Gameplay.Actions.Dodge")
											return r27.IsDribbling()
										end
										r4_4 = upv5[17]
									end
								end
								return r4_4
							end
							return upv5[17]
						end
						return upv5[17]
					end
					return upv5[17]
				end
				return upv5[17]
			end
		end
	end
	return upv5[17]
end

return payload_fn_220
end

end)()
builders.Scanner=(function()
-- Discover actors separately from acting on them. A stale or despawned actor
-- cannot abort the same-frame checks for another opponent.
return function(c)
 local settings,lifecycle,gate,timers,resolve,constants=c[1],c[2],c[3],c[4],c[5],c[6]
 local actors,character,actorContext,threats,world,runtime,act=c[7],c[8],c[9],c[10],c[11],c[12],c[13]
 local valid,onError=c[14],c[15]
 local function report(message,model)if onError then onError(message,model)end end
 return function(now)
  if not settings.AutoDribble or not lifecycle.Running or not gate()then return false end
  if now>=timers.dribbleScan then
   timers.dribbleScan=now+.15
   local slide=resolve('Modules.Actions.SlideTackle')
   local charge=resolve('Modules.Actions.ActionChargeState')
   local own=character()
   local serverTime=world:GetServerTimeNow()
   for _,model in actors()do
    local ok,threat=pcall(function()
     if model==own or not model.Parent or valid and not valid(model)then return false end
     local untilTime=slide.GetSlidingUntil(model)
     actorContext.Character=model
     return type(untilTime)=='number'and untilTime>serverTime or charge.IsCharging(actorContext)
    end)
    if ok then threats[model]=threat and true or nil
    else threats[model]=nil;report(threat,model)end
   end
   for model,record in runtime.dribbleCharges do
    if not model.Parent or serverTime-record.startedAt>(record.ended and 3 or constants[179])then
     runtime.dribbleCharges[model]=nil
    end
   end
  end
  -- Native events add to this set immediately. Only an accepted dribble stops
  -- the loop; rejection/error from one opponent leaves every other one eligible.
  for model in threats do
   if not model.Parent or model==character()then threats[model]=nil
   elseif act(now,model)then return true end
  end
  return false
 end
end
end)()

-- New live adapter for recovered payloads. Adapter settings below are new defaults,
-- not recovered original scalar upvalues. The geometry bodies are recovered code.
local env=getgenv()
local replicated=game:GetService('ReplicatedStorage')
local players=game:GetService('Players')
local player=players.LocalPlayer
local modules={}
local function resolve(path)
    if modules[path]~=nil then return modules[path] end
    local object=replicated
    for name in path:gmatch('[^.]+') do object=object and object:FindFirstChild(name) end
    assert(object and object:IsA('ModuleScript'),'Missing module '..path)
    local value=require(object)
    modules[path]=value
    return value
end
local constants=builders.Constants()
local actors=resolve('Modules.Characters.Actors')
local motion=resolve('Modules.Characters.CharacterMotion')
local renderer=resolve('Client.Gameplay.Ball.Renderer')
local teams=resolve('Client.Gameplay.ActorTeams')
local match=resolve('Modules.Gameplay.MatchSettings')
local controls=resolve('Modules.Gameplay.Controls')
local dodge=resolve('Client.Gameplay.Actions.Dodge')
local slide=resolve('Modules.Actions.SlideTackle')
local charge=resolve('Modules.Actions.ActionChargeState')
local hitboxes=resolve('Modules.Gameplay.HitboxSettings')
-- Resolve all indexed module names used in recovered scanner/action paths.
for _,index in {50,102,133,185} do resolve(constants[index]) end
assert(type(hitboxes.GetSegmentEnterAlpha)=='function','Hitbox segment API changed')
assert(type(motion.GetPosition)=='function' and type(motion.GetVelocity)=='function','Motion API changed')
assert(type(actors.GetAllCharacterModels)=='function','Actors API changed')
local old=env.KaliRecoveredAutoDribble
local savedDribbleSettings=old and table.clone(old.Settings)
if old and old.Destroy then old.Destroy() end
local settings={AutoDribble=true,AutoDribbleAsGoalkeeper=true,ScanRange=28,ReactionLeadSeconds=0.02,
    LookaheadExtraSeconds=0.02,FixedLeadSeconds=0.01,RewindSeconds=0.05,BodyPadding=0.1}
if savedDribbleSettings then for k,v in savedDribbleSettings do if type(settings[k])==type(v)then settings[k]=v end end end
local lifecycle={Running=true}
local runtime={dribbleCharges={},dribblePing=0,dribblePingAt=os.clock()}
local timers={dribble=0,dribbleScan=0,unequip=0}
local actorContext={}
local threats={}
local stats={steps=0,actions=0,accepted=0,slideChecks=0,slideThreats=0,chargeChecks=0,chargeThreats=0,events=0,errors={}}
local connections={}
local destroyed=false
local function character()return player.Character end
local function root()
    local model=character()
    return model and model:FindFirstChild('HumanoidRootPart')
end
local function possession()
    if not character() then return false end
    return renderer.IsBoundBallOwnedBy(player.UserId) or renderer.GetBallOwnedBy(player.UserId)~=nil
end
local dribblePriority=(function()
-- Auto Dribble protects an ordinary ground shot, but yields committed combos.
return function(c)
 local function active(key)
  local feature=c.Env[key]
  return feature and type(feature.IsActive)=='function'and feature.IsActive()
 end
 return function()
  local pass=c.Env.ForbiddenPassAssist
  if pass and pass.IsActive()then return false,'pass or catch owns input'end
  if c.Pass.IsCharging()then return false,'native pass charging'end
  if active('ForbiddenReboundAssist')then return false,'wall rebound'end
  if active('ForbiddenDribbleTrick')then return false,'Q / Dribble trick'end
  if active('ForbiddenShotFeints')then return false,'manual fake shot'end
  if active('ForbiddenAutoVolley')then return false,'incoming Auto Volley'end
  local shot=c.Env.KaliRecoveredShotAim
  if shot and shot.IsOwnVolleyCombo and shot.IsOwnVolleyCombo()then return false,'Q / X combo'end
  if c.Shoot.IsVolleyCharging()then return false,'native airborne charge'end
  return true,'ready'
 end
end

end)()({Env=env,Shoot=resolve('Client.Gameplay.Actions.Shoot'),Pass=resolve('Client.Gameplay.Actions.Pass')})
local function keeperDribbleAllowed()
    if settings.AutoDribbleAsGoalkeeper~=false then return true end
    local model=character()
    return model~=nil and not match.IsGoalkeeperCharacter(model)
end
local function gate()
    if not keeperDribbleAllowed()then stats.gateReason='goalkeeper dribble disabled';return false end
    local allowed,reason=dribblePriority()
    stats.gateReason=reason
    if not allowed then stats.priorityBlocks=(stats.priorityBlocks or 0)+1;return false end
    local model=character()
    local humanoid=model and model:FindFirstChildOfClass('Humanoid')
    return lifecycle.Running and settings.AutoDribble and humanoid~=nil and humanoid.Health>0 and root()~=nil and possession()
end
local dribbleRecovery=(function()
-- Bounded retry for transient native errors; never changes the user's toggle.
return function(c)
 local failures,nextAt,revision=0,0,0
 local api={}
 function api.Ready()return c.Clock()>=nextAt end
 function api.Reset()failures=0;nextAt=0;revision+=1 end
 function api.Call(callback,...)
  if not api.Ready()then return false,'retry pending' end
  local before=revision
  local ok,value=pcall(callback,...)
  if ok then if revision==before then failures=0 end;return true,value end
  revision+=1;failures+=1
  nextAt=c.Clock()+math.min(.5,.05*2^math.min(failures-1,4))
  c.Error(value,nextAt)
  return false,value
 end
 return api
end

end)()({Clock=os.clock,Error=function(value,nextAt)
 stats.errorTotal=(stats.errorTotal or 0)+1
 stats.retryAt=nextAt;stats.lastError=tostring(value)
 if #stats.errors>=8 then table.remove(stats.errors,1)end
 stats.errors[#stats.errors+1]=stats.lastError
end})
local function protected(callback,...)return dribbleRecovery.Call(callback,...)end
local function valid(model)
    local humanoid=model:FindFirstChildOfClass('Humanoid')
    local targetRoot=model:FindFirstChild('HumanoidRootPart')
    local ownRoot=root()
    return humanoid~=nil and humanoid.Health>0 and targetRoot~=nil and ownRoot~=nil and (targetRoot.Position-ownRoot.Position).Magnitude<=settings.ScanRange
end
local function velocity(model)return motion.GetVelocity(model) end
local function delay(model)return motion.GetDisplayDelaySeconds(model) end
local function body()
    local part=assert(root(),'Local root missing')
    local humanoid=character():FindFirstChildOfClass('Humanoid')
    return {wide=part.Size.X*0.5,deep=part.Size.Z*0.5,high=part.Size.Y*0.5,
        low=-(part.Size.Y*0.5+humanoid.HipHeight)}
end
local trajectory=builders.Trajectory({workspace})
local sweep=builders.Sweep({{CFrame=CFrame.identity},trajectory,constants})
local slideThreat=builders.SlideThreat({constants,table.clone,velocity,sweep})
local chargeMinimum=builders.ChargeMinimum({resolve,constants})
local kickGeometry=builders.KickGeometry({{},settings.BodyPadding,constants,{CFrame=CFrame.identity}})
local chargeThreat=builders.ChargeThreat({resolve,motion.GetPosition,runtime,constants,
    settings.LookaheadExtraSeconds,settings.FixedLeadSeconds,chargeMinimum,velocity,Vector3.new(1,0,1),
    delay,settings.RewindSeconds,body,kickGeometry})
local function trigger(kind,path)
    -- Recheck at dispatch: a role/setting change may happen after scanning.
    if kind=='Dribble'and not keeperDribbleAllowed()then
        stats.gateReason='goalkeeper dribble disabled';return false
    end
    local module=resolve(path)
    local input=controls.CreateInput(kind)
    assert(input,'Cannot create '..kind..' input')
    stats.actions+=1
    local began,accepted=pcall(module.HandleInputBegan,input,false)
    local ended,endError=pcall(module.HandleInputEnded,input)
    if not began then error(accepted)end
    if not ended then error(endError)end
    local active=dodge.IsDribbling()
    stats.lastTrigger={at=os.clock(),inputAccepted=accepted==true,dribbling=active,
        cooldown=controls.GetCooldownRemaining('Dribble'),owner=renderer.GetOwnedUserId()}
    if active then stats.accepted+=1;stats.lastAcceptedAt=os.clock()
    elseif accepted~=true then
        -- The previous action path reserved 80ms even for a rejected native
        -- input. Retry on a later frame; retain the game's actual cooldown.
        timers.dribble=math.min(timers.dribble,os.clock()+1/120)
        stats.rejectedInputs=(stats.rejectedInputs or 0)+1
    end
end
local actionContext={runtime,resolve,root,character,constants,actorContext,
    function()local model=character();return model and teams.GetCharacterTeamName(model)end,
    valid,threats,timers,possession,settings,
    function()local model=character();return model~=nil and match.IsGoalkeeperCharacter(model)end,
    player,settings.LookaheadExtraSeconds,delay,workspace,
    function(...)
        stats.slideChecks+=1
        local arguments=table.pack(...)
        arguments[7]+=settings.ReactionLeadSeconds
        local result=slideThreat(table.unpack(arguments,1,arguments.n))
        if result then stats.slideThreats+=1 end
        return result
    end,
    function(...)
        stats.chargeChecks+=1
        local arguments=table.pack(...)
        arguments[5]+=settings.ReactionLeadSeconds
        local result=chargeThreat(table.unpack(arguments,1,arguments.n))
        if result then stats.chargeThreats+=1 end
        return result
    end,protected,trigger}
local makeDribbleTargetAction=(function()
-- One broken actor must not pause defense against every other actor.
return function(c)
 local failed=setmetatable({},{__mode='k'})
 local busy=false
 return function(now,target)
  if busy or not target or failed[target]and now<failed[target]then return false end
  busy=true
  local ok,accepted=pcall(c.Action,now,target)
  busy=false
  if not ok then
   failed[target]=now+.05
   c.Error(accepted,target)
   return false
  end
  failed[target]=nil
  return accepted==true
 end
end
end)()

local act=makeDribbleTargetAction({Action=builders.Action(actionContext),Error=function(message,target)
 stats.targetErrors=(stats.targetErrors or 0)+1
 stats.lastTargetError=tostring(message):sub(1,240)
end})
local scanner=builders.Scanner({settings,lifecycle,gate,timers,resolve,constants,
    actors.GetAllCharacterModels,character,actorContext,threats,workspace,runtime,act,valid,
 function(message,target)
  stats.targetErrors=(stats.targetErrors or 0)+1
  stats.lastTargetError=tostring(message):sub(1,240)
 end})
local threatEvent=builders.ThreatEvent({lifecycle,settings,constants,character,runtime,threats,gate,
 function(_,model)
  if model and model~=character()then threats[model]=true end
  return false -- The scanner validates native state once on the next Heartbeat.
 end})
-- New native-state bridge. The broken original223 decompilation is excluded.
local function chargeChanged(actor,charging)
    local model=typeof(actor)=='Instance'and actor:IsA('Model')and actor or actor and actor.Character
    if not model or model==character()then return end
    local record=runtime.dribbleCharges[model]
    if charging then
        if not record or record.ended then
            runtime.dribbleCharges[model]={startedAt=workspace:GetServerTimeNow(),ended=false,fallback=true}
        end
        threats[model]=true
    elseif record then
        record.ended=true;record.sawChargeOff=true;record.fallback=nil
    end
    threatEvent(model,charging)
end
local function connect(signal,callback)
    connections[#connections+1]=signal:Connect(function(...)
        if lifecycle.Running and settings.AutoDribble then stats.events+=1;protected(callback,...) end
    end)
end
connect(slide.SlidingUntilChanged.Event,threatEvent)
connect(charge.StateChanged.Event,chargeChanged)
local api={Settings=settings,Stats=stats,Runtime=runtime,Version="2026-12-03-r83-dribble-role-toggle"}
function api.ValidateBindings()
    local ownRoot=root()
    assert(ownRoot,'Local root missing')
    local target
    for _,model in actors.GetAllCharacterModels() do
        local humanoid=model:FindFirstChildOfClass('Humanoid')
        if model~=character() and humanoid and humanoid.Health>0 and model:FindFirstChild('HumanoidRootPart') then target=model;break end
    end
    assert(target,'No other live character available for diagnostics')
    local targetRoot=target:FindFirstChild('HumanoidRootPart')
    local now=workspace:GetServerTimeNow()
    -- Synthetic timing/charge inputs exercise recovered math against real game
    -- modules. No input/action is sent; the previous research record is restored.
    local slideOK,slideResult=pcall(slideThreat,slide,hitboxes,targetRoot,ownRoot,
        now+slide.Constants.TotalMotionSeconds-0.3,now,0.4,delay(target),delay(target)+0.1)
    local previous=runtime.dribbleCharges[target]
    runtime.dribbleCharges[target]={startedAt=now-1,ended=false,aim=targetRoot.CFrame.LookVector}
    local chargeOK,chargeResult=pcall(chargeThreat,hitboxes,target,ownRoot,now,0.1)
    runtime.dribbleCharges[target]=previous
    return {slide={ok=slideOK,result=tostring(slideResult)},charge={ok=chargeOK,result=tostring(chargeResult)},
        diagnosticInputs=true,gameActionsSent=false}
end
function api.Status()
    local cacheCount=0;for _ in threats do cacheCount+=1 end
    return {enabled=lifecycle.Running and settings.AutoDribble,destroyed=destroyed,goalkeeperEnabled=settings.AutoDribbleAsGoalkeeper~=false,
        possession=possession(),steps=stats.steps,actions=stats.actions,accepted=stats.accepted,
        slideChecks=stats.slideChecks,slideThreats=stats.slideThreats,chargeChecks=stats.chargeChecks,
        chargeThreats=stats.chargeThreats,events=stats.events,errors=stats.errorTotal or 0,lastError=stats.lastError,retryAt=stats.retryAt,cachedTargets=cacheCount,gateReason=stats.gateReason,priorityBlocks=stats.priorityBlocks or 0,lastTrigger=stats.lastTrigger,targetErrors=stats.targetErrors or 0,lastTargetError=stats.lastTargetError,rejectedInputs=stats.rejectedInputs or 0}
end
function api.SetGoalkeeperEnabled(enabled)
    assert(not destroyed,'Auto Dribble was unloaded')
    settings.AutoDribbleAsGoalkeeper=enabled==true
    timers.dribbleScan=0
    local model=character()
    if model and match.IsGoalkeeperCharacter(model)then
        table.clear(threats);table.clear(runtime.dribbleCharges)
    end
end
function api.SetEnabled(enabled)
    assert(not destroyed,'Auto Dribble was unloaded')
    settings.AutoDribble=enabled==true
    dribbleRecovery.Reset()
    table.clear(threats);table.clear(runtime.dribbleCharges)
    timers.dribble=0;timers.dribbleScan=0;timers.unequip=0
    print('[recovered-auto-dribble] '..(settings.AutoDribble and 'ON' or 'OFF'))
end
function api.Destroy()
    if destroyed then return end
    destroyed=true;lifecycle.Running=false;settings.AutoDribble=false
    for _,connection in connections do connection:Disconnect() end
    table.clear(connections);table.clear(threats);table.clear(runtime.dribbleCharges)
    if env.KaliRecoveredAutoDribble==api then env.KaliRecoveredAutoDribble=nil end
end
env.KaliRecoveredAutoDribble=api
local busy=false
connections[#connections+1]=game:GetService('RunService').Heartbeat:Connect(function()
    if busy or not lifecycle.Running or not settings.AutoDribble or not dribbleRecovery.Ready()then return end
    busy=true;stats.steps+=1
    protected(scanner,os.clock())
    busy=false
end)
connections[#connections+1]=game:GetService('UserInputService').InputBegan:Connect(function(input,processed)
    if env.ForbiddenUI then return end
    if processed then return end
    if input.KeyCode==Enum.KeyCode.F6 then api.SetEnabled(not settings.AutoDribble) end
    if input.KeyCode==Enum.KeyCode.F7 then api.Destroy() end
end)
task.delay(3,function()if not destroyed then print('KALI_AUTO_DRIBBLE_STATUS '..game:GetService('HttpService'):JSONEncode(api.Status()))end end)
print('[recovered-auto-dribble] Installed. F6 toggle; F7 unload. Ball ownership required.')
return api

end)()
end


local function normalizeInterfaceSettings(input,resetHeld)
 local out=table.clone(input or{})
 if not out['keeper.KeeperPassPolicyR73']then
  out['keeper.KeeperReactToMisses']=false;out['dive.coverVolley']=false
  out['keeper.KeeperPassPolicyR73']=true
 end
 out['keeper.KeeperReactToMisses']=false
 if type(out['keeper.enabled'])~='boolean'and type(out['keeper.AutoGoalkeeper'])=='boolean'then out['keeper.enabled']=out['keeper.AutoGoalkeeper']end
 if resetHeld then
  for id,key in {keeper='keeper.enabled',dive='dive.enabled',stamina='stamina.enabled',dribble='dribble.enabled'}do
   if out['bindmode.'..id]=='Hold'then out[key]=false elseif out['bindmode.'..id]=='Always'then out[key]=true end
  end
 end
 if type(out['keeper.enabled'])=='boolean'then out['keeper.AutoGoalkeeper']=out['keeper.enabled']end
 return out
end
local createModernInterface = function(options)
options = options or {}
--[[
	FORBIDDEN 3 · Aurora UI
	==========================================================================
	Нативная анимированная UI-библиотека для Forbidden (Luau, без ассетов).

	  • 20 тем + свой акцент (hue) + радужный режим, плавная смена цветов
	  • Анимированная светящаяся обводка окна, сплэш при запуске
	  • Скользящий индикатор вкладок, переходы страниц, ripple-клики
	  • Раскрывающиеся карточки функций со статусом в реальном времени
	  • Поиск по настройкам, всплывающие списки с поиском
	  • Тосты, окно биндов, ватермарка (FPS / пинг / время), кнопка для мобилок
	  • Конфиги (файлы + буфер обмена), HUD боя в стиле темы
	  • Масштаб, скорость анимаций, режим «меньше анимаций», размытие фона

	Контракт с логикой (совместим со старой библиотекой):
	  createModernInterface({ Load, OnChanged, Action, Save, StaminaMaximum })
	  ui:SetSettings, ui:GetSettings, ui:SetFeatureStatus, ui:SetStaminaMaximum,
	  ui:UpdateServerList, ui:Notify, ui.IsVisible, ui:IsCapturing, ui:Destroy,
	  ui:OpenFeature, ui:CreateHUD, ui.set
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local LP = Players.LocalPlayer

local VERSION = "3.0"
local GUI_NAME = "ForbiddenVikiR80UI"
local HUD_NAME = "ForbiddenVikiR80HUD"
local PREF_PATH = "ForbiddenVikiR102/vesper-ui.json"
local CONFIG_DIR = "ForbiddenVikiR102/configs"
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local API = { version = VERSION, Components = {} }
local alive = true
local pointerEpoch = 0
local connections = {}
local function on(signal, fn)
	local c = signal:Connect(fn)
	connections[#connections + 1] = c
	return c
end

--------------------------------------------------------------------------------
-- Утилиты
--------------------------------------------------------------------------------
local function clamp(v, a, b)
	if v < a then return a elseif v > b then return b end
	return v
end
local function snap(v, step)
	if not step or step <= 0 then return v end
	return math.floor(v / step + 0.5) * step
end
local function hex(s)
	local r, g, b = string.match(s, "#?(%x%x)(%x%x)(%x%x)")
	return Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
end
local function decimals(step)
	if not step or step >= 1 then return 0 end
	local s = string.format("%.6f", step)
	s = s:gsub("0+$", "")
	local dot = s:find("%.")
	return dot and (#s - dot) or 0
end
local function lower(s)
	s = string.lower(tostring(s or ""))
	local ok, out = pcall(function()
		local buf = {}
		for _, c in utf8.codes(s) do
			if c >= 0x410 and c <= 0x42F then c += 32 elseif c == 0x401 then c = 0x451 end
			buf[#buf + 1] = utf8.char(c)
		end
		return table.concat(buf)
	end)
	return ok and out or s
end
local function luminance(c) return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B end

local FS = {}
function FS.ok() return type(writefile) == "function" and type(readfile) == "function" end
function FS.folder(path)
	if type(makefolder) ~= "function" or not path or path == "" then return end
	local acc = ""
	for part in string.gmatch(path, "[^/]+") do
		acc = acc == "" and part or (acc .. "/" .. part)
		pcall(function()
			if type(isfolder) == "function" and isfolder(acc) then return end
			makefolder(acc)
		end)
	end
end
function FS.readJSON(path)
	if not FS.ok() then return nil end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if ok and type(data) == "table" then return data end
	return nil
end
function FS.writeJSON(path, data)
	if not FS.ok() then return false end
	FS.folder(path:match("^(.*)/[^/]+$"))
	local ok = pcall(function() writefile(path, HttpService:JSONEncode(data)) end)
	return ok
end
function FS.list(dir)
	local names = {}
	if type(listfiles) ~= "function" then return names end
	local ok, files = pcall(listfiles, dir)
	if not ok or type(files) ~= "table" then return names end
	for _, p in ipairs(files) do
		local n = tostring(p):match("([^/\\]+)%.json$")
		if n then names[#names + 1] = n end
	end
	table.sort(names, function(a, b) return lower(a) < lower(b) end)
	return names
end
function FS.delete(path)
	if type(delfile) == "function" then pcall(delfile, path) end
end

--------------------------------------------------------------------------------
-- Предпочтения интерфейса (отдельно от игровых настроек)
--------------------------------------------------------------------------------
local prefs = {
	theme = "Emerald", customAccent = false, hue = 0.72, rainbow = false,
	scale = 1, speed = 1, reduced = false, blur = false, glow = true,
	watermark = true, keybinds = true, mobileButton = UIS.TouchEnabled and not UIS.KeyboardEnabled,
	phoneScale = 1, phoneWidth = .96, phoneHeight = .94,
	winW = 740, winH = 540, winPos = false, kbPos = false, wmPos = false, mbPos = false,
	open = {}, page = "goalkeeper", splash = true,
}
local prefDefaults=table.clone(prefs)
do
	local saved = FS.readJSON(PREF_PATH)
	if saved then
		for k, v in pairs(saved) do
			if prefs[k] == nil or type(prefs[k]) == type(v) or prefs[k] == false then prefs[k] = v end
		end
	end
	if type(prefs.open) ~= "table" then prefs.open = {} end
	prefs.scale = clamp(tonumber(prefs.scale) or 1, 0.6, 1.5)
	prefs.speed = clamp(tonumber(prefs.speed) or 1, 0.4, 2.5)
end
if not prefs.compactStyleV2 then prefs.glow=true;prefs.reduced=false;prefs.splash=true;prefs.compactStyleV2=true end
local prefPending = false
local function savePrefs()
	if prefPending then return end
	prefPending = true
	task.delay(0.8, function()
		prefPending = false
		if alive then FS.writeJSON(PREF_PATH, prefs) end
	end)
end

--------------------------------------------------------------------------------
-- Игровые значения + хранилище
--------------------------------------------------------------------------------
prefs.theme='Emerald';prefs.customAccent=false;prefs.rainbow=false
local values = {}
do
	local loaded = options.Load and options.Load() or {}
	for k, v in pairs(type(loaded.settings) == "table" and loaded.settings or {}) do values[k] = v end
end
local staminaMax = type(options.StaminaMaximum) == "number" and math.max(1, options.StaminaMaximum) or 280

local watchers = {}
local function isPref(key) return string.sub(key, 1, 5) == "pref:" end
local function get(key)
	if isPref(key) then return prefs[string.sub(key, 6)] end
	return values[key]
end
local function emit(key, v)
	local list = watchers[key]
	if not list then return end
	for _, fn in ipairs(list) do
		local ok, err = pcall(fn, v)
		if not ok then warn("[Forbidden UI] " .. tostring(err)) end
	end
end
local function watch(key, fn)
	watchers[key] = watchers[key] or {}
	table.insert(watchers[key], fn)
	return fn
end
local gamePending = false
local function saveGame()
	if gamePending then return end
	gamePending = true
	task.delay(0.5, function()
		gamePending = false
		if alive and options.Save then pcall(options.Save) end
	end)
end
local function set(key, v, silent)
	if isPref(key) then
		prefs[string.sub(key, 6)] = v
		emit(key, v)
		savePrefs()
		return
	end
	if values[key] == v then return end
	values[key] = v
	emit(key, v)
	if not silent then
		if options.OnChanged then
			local ok, err = pcall(options.OnChanged, key, v)
			if not ok then warn("[Forbidden UI] OnChanged: " .. tostring(err)) end
		end
		saveGame()
	end
end

--------------------------------------------------------------------------------
-- Темы
--------------------------------------------------------------------------------
local Themes = {
	{ name = "Forbidden", bg = "0D0E14", side = "111219", card = "161821", elev = "1E202C", stroke = "2A2D3B", text = "EEF0F8", sub = "A4A9BD", muted = "676C84", accent = "8B7CFF", accent2 = "D27CFF", good = "5BE3A1", warn = "FFC15E", bad = "FF6B81" },
	{ name = "Midnight", bg = "0A0E17", side = "0D1220", card = "121929", elev = "1A2337", stroke = "263149", text = "E8EEFA", sub = "9EABC7", muted = "5E6B88", accent = "4F8BFF", accent2 = "6FE3FF", good = "4ADE9A", warn = "FBBF4C", bad = "FF5D73" },
	{ name = "Ocean", bg = "081217", side = "0B171D", card = "0F1E26", elev = "162832", stroke = "213742", text = "E3F6FA", sub = "92B3BE", muted = "55737E", accent = "00BFFF", accent2 = "00E5B0" },
	{ name = "Sakura", bg = "140D12", side = "191017", card = "1F141C", elev = "2A1B26", stroke = "3A2634", text = "FBEAF2", sub = "C9A3B6", muted = "8A6478", accent = "FF6FAE", accent2 = "FFB0D0" },
	{ name = "Emerald", bg = "09120E", side = "0C1712", card = "101E18", elev = "172921", stroke = "22382D", text = "E4F7EC", sub = "98BCA8", muted = "5A7D69", accent = "2DD88F", accent2 = "A3E635" },
	{ name = "Crimson", bg = "130A0C", side = "180D10", card = "1F1115", elev = "2A171C", stroke = "3A2027", text = "FAE8EB", sub = "C79CA4", muted = "875E66", accent = "FF4560", accent2 = "FF8A4C" },
	{ name = "Sunset", bg = "140E0B", side = "1A120E", card = "211813", elev = "2C201A", stroke = "3C2C23", text = "FCEFE6", sub = "CBAA96", muted = "8C6E5C", accent = "FF8A3D", accent2 = "FF4F8B" },
	{ name = "Aurora", bg = "091114", side = "0C161A", card = "101D22", elev = "17272E", stroke = "22363E", text = "E4F6F4", sub = "98BDBA", muted = "5A7E7C", accent = "3DF5C4", accent2 = "9B6CFF" },
	{ name = "Cyberpunk", bg = "0C0A12", side = "110E19", card = "171322", elev = "211B30", stroke = "2F2643", text = "F5F0FF", sub = "B6A9D1", muted = "726690", accent = "F5E400", accent2 = "FF2E88" },
	{ name = "Nord", bg = "242933", side = "2A2F3A", card = "2E3440", elev = "3B4252", stroke = "434C5E", text = "ECEFF4", sub = "C2CAD8", muted = "8690A3", accent = "88C0D0", accent2 = "81A1C1", good = "A3BE8C", warn = "EBCB8B", bad = "BF616A" },
	{ name = "Dracula", bg = "1E1F29", side = "21222C", card = "282A36", elev = "343746", stroke = "44475A", text = "F8F8F2", sub = "C5C8DA", muted = "7D82A0", accent = "BD93F9", accent2 = "FF79C6", good = "50FA7B", warn = "F1FA8C", bad = "FF5555" },
	{ name = "Gruvbox", bg = "1D2021", side = "202324", card = "282828", elev = "32302F", stroke = "45403D", text = "EBDBB2", sub = "BDAE93", muted = "7C6F64", accent = "FABD2F", accent2 = "FE8019", good = "B8BB26", warn = "FABD2F", bad = "FB4934" },
	{ name = "Monokai", bg = "1B1C18", side = "1F201B", card = "272822", elev = "31322B", stroke = "3E3D32", text = "F8F8F2", sub = "C4C3B5", muted = "75715E", accent = "A6E22E", accent2 = "66D9EF", good = "A6E22E", warn = "E6DB74", bad = "F92672" },
	{ name = "Rosé Pine", bg = "191724", side = "1C1A29", card = "1F1D2E", elev = "26233A", stroke = "393552", text = "E0DEF4", sub = "B4B0D0", muted = "6E6A86", accent = "EBBCBA", accent2 = "C4A7E7", good = "9CCFD8", warn = "F6C177", bad = "EB6F92" },
	{ name = "Catppuccin", bg = "11111B", side = "181825", card = "1E1E2E", elev = "313244", stroke = "45475A", text = "CDD6F4", sub = "A6ADC8", muted = "6C7086", accent = "CBA6F7", accent2 = "89B4FA", good = "A6E3A1", warn = "F9E2AF", bad = "F38BA8" },
	{ name = "Amethyst Gold", bg = "100D14", side = "15111A", card = "1B1622", elev = "251E2E", stroke = "352B40", text = "F5EEDF", sub = "C6B8A0", muted = "85776A", accent = "E8B04A", accent2 = "B07CFF" },
	{ name = "Matrix", bg = "050A06", side = "07100A", card = "0B160E", elev = "112016", stroke = "1B3322", text = "D7FFE5", sub = "86C79C", muted = "4C7D5B", accent = "00FF7F", accent2 = "7CFFB2", good = "00FF7F", warn = "E3FF4D", bad = "FF4D6A" },
	{ name = "Graphite", bg = "0C0C0E", side = "111113", card = "17171A", elev = "202024", stroke = "2C2C31", text = "F2F2F3", sub = "A9A9B0", muted = "6A6A72", accent = "F0F0F0", accent2 = "9C9CA6" },
	{ name = "Ice", bg = "0B1016", side = "0E141C", card = "131A24", elev = "1B2430", stroke = "273242", text = "EAF6FF", sub = "A3B8CC", muted = "62778C", accent = "A5F3FC", accent2 = "C4B5FD" },
	{ name = "Snow", light = true, bg = "EEF1F7", side = "E6EAF2", card = "FFFFFF", elev = "F3F5FA", stroke = "D9DEE9", text = "1A1D29", sub = "545B72", muted = "8B91A7", accent = "6C5CE7", accent2 = "A55EEA", good = "16A34A", warn = "D97706", bad = "E11D48" },
}
local function themeByName(n)
	for _, t in ipairs(Themes) do if t.name == n then return t end end
	return Themes[1]
end

local P = {}
local function derive(p, t)
	p.accentSoft = p.accent:Lerp(p.card, t.light and 0.84 or 0.8)
	p.onAccent = luminance(p.accent:Lerp(p.accent2, 0.5)) > 0.66 and hex(t.light and t.text or t.bg) or WHITE
	return p
end
local function computePalette()
	local t = themeByName(prefs.theme)
	local base = Themes[1]
	local p = {}
	for _, k in ipairs({ "bg", "side", "card", "elev", "stroke", "text", "sub", "muted", "accent", "accent2", "good", "warn", "bad" }) do
		p[k] = hex(t[k] or base[k])
	end
	if prefs.customAccent then
		p.accent = Color3.fromHSV(prefs.hue % 1, 0.62, 1)
		p.accent2 = Color3.fromHSV((prefs.hue + 0.09) % 1, 0.55, 1)
	end
	p.cardHover = p.card:Lerp(p.elev, 0.6)
	p.track = p.elev:Lerp(p.stroke, 0.65)
	p.white = WHITE
	p.black = BLACK
	return derive(p, t)
end
P = computePalette()

-- Реестр раскрашенных свойств: смена темы плавно перекрашивает всё.
local painted = {}
local gradients = {}
local function dur(t)
	if prefs.reduced then return 0 end
	return t / math.max(prefs.speed, 0.1)
end
local function tw(inst, t, props, style, dir)
	if not inst then return nil end
	local d = dur(t)
	if d <= 0.001 then
		for k, v in pairs(props) do inst[k] = v end
		return nil
	end
	local tween = TweenService:Create(inst, TweenInfo.new(d, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end
local function paint(inst, prop, token)
	local m = painted[inst]
	if not m then m = {}; painted[inst] = m end
	m[prop] = token
	inst[prop] = P[token]
	return inst
end
local function repaint(inst, prop, token, t)
	local m = painted[inst]
	if not m then m = {}; painted[inst] = m end
	m[prop] = token
	tw(inst, t or 0.2, { [prop] = P[token] })
end
local function gradientColors(kind)
	if kind == "ring" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, P.accent), ColorSequenceKeypoint.new(0.5, P.accent2), ColorSequenceKeypoint.new(1, P.accent),
		})
	elseif kind == "good" then
		return ColorSequence.new(P.good, P.accent)
	end
	return ColorSequence.new(P.accent, P.accent2)
end
local function refreshGradients()
	for g, kind in pairs(gradients) do g.Color = gradientColors(kind) end
end
local function applyTheme(animated)
	P = computePalette()
	for inst, m in pairs(painted) do
		for prop, token in pairs(m) do
			if inst.Parent then pcall(function() if animated then tw(inst, 0.18, { [prop] = P[token] }) else inst[prop] = P[token] end end) end
		end
	end
	refreshGradients()
	emit("theme", prefs.theme)
end
local ACCENT_TOKENS = { accent = true, accent2 = true, accentSoft = true, onAccent = true }
local function rainbowStep()
	local h = (os.clock() * 0.07) % 1
	P.accent = Color3.fromHSV(h, 0.62, 1)
	P.accent2 = Color3.fromHSV((h + 0.12) % 1, 0.58, 1)
	derive(P, themeByName(prefs.theme))
	for inst, m in pairs(painted) do
		for prop, token in pairs(m) do
			if ACCENT_TOKENS[token] then inst[prop] = P[token] end
		end
	end
	refreshGradients()
end

--------------------------------------------------------------------------------
-- Конструкторы
--------------------------------------------------------------------------------
local function new(class, props)
	local o = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else o[k] = v end
	end
	if o:IsA("GuiObject") and (props == nil or props.BorderSizePixel == nil) then o.BorderSizePixel = 0 end
	if parent then o.Parent = parent end
	return o
end
local function frame(parent, props)
	props = props or {}
	props.Parent = parent
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 1 end
	return new("Frame", props)
end
local function corner(p, r)
	return new("UICorner", { CornerRadius = r == true and UDim.new(1, 0) or UDim.new(0, r or 8), Parent = p })
end
local function strokeOf(p, token, trans, thick)
	local s = new("UIStroke", { Thickness = thick or 1, Transparency = trans or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p })
	paint(s, "Color", token or "stroke")
	return s
end
local function padding(p, l, r, t, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or l or 0),
		PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or t or 0), Parent = p,
	})
end
local function vlist(p, gap, halign)
	return new("UIListLayout", { Padding = UDim.new(0, gap or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left, Parent = p })
end
local function hlist(p, gap, valign, halign)
	return new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, gap or 0),
		SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = valign or Enum.VerticalAlignment.Center,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left, Parent = p })
end
local function accentGradient(parent, rotation, kind)
	local g = new("UIGradient", { Rotation = rotation or 0, Parent = parent })
	gradients[g] = kind or "accent"
	g.Color = gradientColors(kind or "accent")
	return g
end
local FONT = { black = Enum.Font.GothamBlack, bold = Enum.Font.GothamBold, semi = Enum.Font.GothamMedium, reg = Enum.Font.Gotham }
local function text(parent, str, size, font, token, props)
	props = props or {}
	props.Parent = parent
	props.Text = str or ""
	props.TextSize = size or 13
	props.Font = font or FONT.reg
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 1 end
	if props.TextXAlignment == nil then props.TextXAlignment = Enum.TextXAlignment.Left end
	if props.Size == nil then props.Size = UDim2.new(1, 0, 0, (size or 13) + 6) end
	local l = new("TextLabel", props)
	paint(l, "TextColor3", token or "text")
	return l
end
local function button(parent, props)
	props = props or {}
	props.Parent = parent
	props.Text = props.Text or ""
	props.AutoButtonColor = false
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 1 end
	return new("TextButton", props)
end
local function isClick(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
local function ripple(host)
	if prefs.reduced or not host then return end
	local m = UIS:GetMouseLocation()
	local a, s = host.AbsolutePosition, host.AbsoluteSize
	if s.X <= 0 then return end
	local c = frame(host, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0.82, ZIndex = 9,
		Position = UDim2.fromScale((m.X - a.X) / s.X, (m.Y - a.Y) / math.max(s.Y, 1)), Size = UDim2.fromScale(0, 0) })
	paint(c, "BackgroundColor3", "white")
	corner(c, true)
	new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Width, Parent = c })
	tw(c, 0.55, { Size = UDim2.fromScale(2.4, 2.4), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	task.delay(dur(0.6) + 0.05, function() c:Destroy() end)
end
local function draggable(handle, target, onEnd, canStart)
	local dragging, startInput, startPos, moved = false, nil, nil, false
 local ownerInput
	on(handle.InputBegan, function(input)
		if not isClick(input)or canStart and not canStart()then return end
        ownerInput=input
		dragging, moved = true, false
		startInput, startPos = input.Position, target.Position
		local c
		c = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				c:Disconnect()
				if onEnd then onEnd(moved) end
			end
		end)
	end)
	on(UIS.InputChanged, function(input)
		if not dragging then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if ownerInput and ownerInput.UserInputType==Enum.UserInputType.Touch and input~=ownerInput then return end
		local d = input.Position - startInput
		if math.abs(d.X) + math.abs(d.Y) > 4 then moved = true end
		local p = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		tw(target, 0.07, { Position = p }, Enum.EasingStyle.Linear)
	end)
	return function() return moved end
end

--------------------------------------------------------------------------------
-- Иконки (рисуются фреймами, без ассетов). Сетка 18×18.
-- {"f"|"o", центрX, центрY, ширина, высота, поворот, скругление}
--------------------------------------------------------------------------------
local ICON = {
	grid = { { "f", 4.5, 4.5, 7, 7, 0, 2 }, { "f", 13.5, 4.5, 7, 7, 0, 2 }, { "f", 4.5, 13.5, 7, 7, 0, 2 }, { "f", 13.5, 13.5, 7, 7, 0, 2 } },
	swords = { { "f", 9, 9, 3, 19, 45, 2 }, { "f", 9, 9, 3, 19, -45, 2 }, { "f", 3.5, 14.5, 5, 2.5, 45, 1 }, { "f", 14.5, 14.5, 5, 2.5, -45, 1 } },
	shield = { { "o", 9, 9, 11, 14, 0, 6 }, { "f", 9, 9, 4.5, 4.5, 45, 1 } },
	person = { { "f", 9, 4.5, 7, 7, 0, "full" }, { "f", 9, 14, 14, 7, 0, 4 } },
	signal = { { "f", 2.5, 14.5, 3, 5, 0, 1 }, { "f", 7, 12.5, 3, 9, 0, 1 }, { "f", 11.5, 10.5, 3, 13, 0, 1 }, { "f", 16, 8.5, 3, 17, 0, 1 } },
	keyboard = { { "o", 9, 9, 15, 10, 0, 3 }, { "f", 5.5, 7.5, 2, 2, 0, 1 }, { "f", 9, 7.5, 2, 2, 0, 1 }, { "f", 12.5, 7.5, 2, 2, 0, 1 }, { "f", 9, 11.5, 8, 2, 0, 1 } },
	layers = { { "o", 7, 7, 9, 7, 0, 3 }, { "o", 11, 11.5, 9, 7, 0, 3 } },
	palette = { { "o", 9, 9, 14, 14, 0, "full" }, { "f", 6, 6.5, 3, 3, 0, "full" }, { "f", 11.5, 5.5, 3, 3, 0, "full" }, { "f", 5.5, 11.5, 3, 3, 0, "full" }, { "f", 12, 12, 4, 4, 0, "full" } },
	power = { { "o", 9, 10, 12, 12, 0, "full" }, { "f", 9, 4, 3, 8, 0, 1.5 } },
	motion = { { "f", 11, 4, 12, 3, 0, "full" }, { "f", 9, 9, 16, 3, 0, "full" }, { "f", 12.5, 14, 9, 3, 0, "full" } },
	plus = { { "f", 9, 9, 4, 15, 0, 2 }, { "f", 9, 9, 15, 4, 0, 2 } },
	arrowUp = { { "f", 9, 11, 3, 12, 0, 1.5 }, { "f", 6.3, 5, 3, 8, 45, 1.5 }, { "f", 11.7, 5, 3, 8, -45, 1.5 } },
	target = { { "o", 9, 9, 14, 14, 0, "full" }, { "o", 9, 9, 6, 6, 0, "full" }, { "f", 9, 9, 2.5, 2.5, 0, "full" } },
	star = { { "f", 9, 9, 3, 17, 0, 1.5 }, { "f", 9, 9, 17, 3, 0, 1.5 }, { "f", 9, 9, 2.5, 11, 45, 1.5 }, { "f", 9, 9, 2.5, 11, -45, 1.5 } },
	search = { { "o", 7.5, 7.5, 9, 9, 0, "full" }, { "f", 13.5, 13.5, 2.5, 7, -45, 1.5 } },
	close = { { "f", 9, 9, 2, 14, 45, 1 }, { "f", 9, 9, 2, 14, -45, 1 } },
	minus = { { "f", 9, 9, 12, 2, 0, 1 } },
	chevron = { { "f", 6.4, 8, 2, 8, -45, 1 }, { "f", 11.6, 8, 2, 8, 45, 1 } },
	check = { { "f", 5.8, 11, 2.5, 6, -45, 1 }, { "f", 11, 8.5, 2.5, 11, 45, 1 } },
	gear = { { "o", 9, 9, 8, 8, 0, "full" } },
}
for i = 0, 7 do
	local a = math.rad(i * 45)
	table.insert(ICON.gear, { "f", 9 + math.cos(a) * 7, 9 + math.sin(a) * 7, 3.4, 3.4, i * 45, 1 })
end
local function Icon(parent, name, token, size, props)
	props = props or {}
	props.Size = UDim2.fromOffset(size or 18, size or 18)
	local holder = frame(parent, props)
	local box = frame(holder, { Size = UDim2.fromOffset(18, 18) })
	if size and size ~= 18 then new("UIScale", { Scale = size / 18, Parent = box }) end
	local parts = {}
	for _, s in ipairs(ICON[name] or ICON.grid) do
		local kind, x, y, w, h, r, rad = s[1], s[2], s[3], s[4], s[5], s[6], s[7]
		local f = frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Rotation = r or 0 })
		if rad then corner(f, rad == "full" and true or rad) end
		if kind == "f" then
			f.BackgroundTransparency = 0
			paint(f, "BackgroundColor3", token)
			parts[#parts + 1] = { f, "BackgroundColor3" }
		else
			local st = new("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
			paint(st, "Color", token)
			parts[#parts + 1] = { st, "Color" }
		end
	end
	local obj = { frame = holder, box = box, parts = parts }
	function obj:setToken(tok, t)
		for _, p in ipairs(parts) do repaint(p[1], p[2], tok, t) end
	end
	return obj
end

--------------------------------------------------------------------------------
-- Корневой ScreenGui и слои
--------------------------------------------------------------------------------
local function guiParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	return LP:WaitForChild("PlayerGui")
end
local parentGui = guiParent()
for _, p in ipairs({ parentGui, LP:FindFirstChild("PlayerGui") }) do
	if p then
		for _, n in ipairs({ GUI_NAME, "ForbiddenPixelBoxing", "ForbiddenInterface" }) do
			local old = p:FindFirstChild(n)
			if old then pcall(function() old:Destroy() end) end
		end
	end
end
local gui = new("ScreenGui", { Name = GUI_NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1000 })
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
pcall(function()gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets end)
gui.Parent = parentGui

local scalers = {}
local function addScaler(parent)
	local s = new("UIScale", { Scale = prefs.scale, Parent = parent })
	scalers[#scalers + 1] = s
	return s
end

local Mobile={compact=false,scale=prefs.scale,rows={},Fit=function()end,CloseDrawer=function()end}
-- Text is measured after reflow; descriptions stay available instead of
-- becoming an ellipsis on a phone. All callbacks remain the existing ones.
Mobile.rows={}
Mobile.measurements=setmetatable({},{__mode='k'})
Mobile.scale=prefs.scale
Mobile.CloseDrawer=function()end
Mobile.Fit=function()end
function Mobile.Wrap(label,width,size)
 width=math.max(24,width)
 width=math.floor(width+.5)
 label.TextWrapped=true;label.TextTruncate=Enum.TextTruncate.None
 label.AutomaticSize=Enum.AutomaticSize.None;label.TextSize=size or label.TextSize
 local previous=Mobile.measurements[label]
 local height
 if previous and previous.text==label.Text and previous.width==width and previous.size==label.TextSize and previous.font==label.Font then height=previous.height
 else
  local ok,bounds=pcall(function()return game:GetService('TextService'):GetTextSize(label.Text,label.TextSize,label.Font,Vector2.new(width,10000))end)
  height=ok and bounds.Y or math.ceil(#label.Text*label.TextSize*.55/width)*math.ceil(label.TextSize*1.3)
  height=math.max(label.TextSize+3,height+2)
  Mobile.measurements[label]={text=label.Text,width=width,size=label.TextSize,font=label.Font,height=height}
 end
 label.Size=UDim2.fromOffset(width,height)
 return height
end
function Mobile.Width(row)return math.max(120,row.AbsoluteSize.X/math.max(Mobile.scale,.1))end
function Mobile.Reflow(row,fn)
 local busy=false
 local function update()
  if busy or not alive then return end
  busy=true;fn(Mobile.Width(row),Mobile.compact);busy=false
 end
 Mobile.rows[#Mobile.rows+1]=update
 on(row:GetPropertyChangedSignal('AbsoluteSize'),update)
 update()
end

local updateFloatingMenu=function()end
local Win = { visible = false, minimized = false }
local Capture = { active = nil }
local Popup = { owner = nil, box = nil }
local Cards, Pages, PageOrder = {}, {}, {}
local statuses, statusListeners = {}, {}
local skinControls, staminaControls = {}, {}
local serverLabels, serverControl = {}, nil
local selectPage
local toast

local function onStatus(id, fn)
	statusListeners[id] = statusListeners[id] or {}
	table.insert(statusListeners[id], fn)
	local s = statuses[id]
	if s then fn(s.text, s.tone) end
end
local function toneToken(tone)
	if tone == "warning" or tone == "warn" then return "warn" end
	if tone == "error" or tone == "bad" then return "bad" end
	if tone == "success" or tone == "good" then return "good" end
	return "muted"
end

--------------------------------------------------------------------------------
-- Тосты
--------------------------------------------------------------------------------
local toastHost = frame(gui, { Name = "Toasts", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(300, 520), ZIndex = 60 })
addScaler(toastHost)
do
	local l = vlist(toastHost, 8, Enum.HorizontalAlignment.Right)
	l.VerticalAlignment = Enum.VerticalAlignment.Bottom
end
local toasts, toastOrder = {}, 0
local KIND = { info = "accent", success = "good", warning = "warn", error = "bad" }
toast = function(title, kind, body, duration)
	if not alive then return end
	kind = KIND[kind] and kind or "info"
	local token = KIND[kind]
	duration = duration or 3.4
	toastOrder += 1
	local h = body and 62 or 46
	local slot = frame(toastHost, { Size = UDim2.new(1, 0, 0, 0), LayoutOrder = toastOrder })
	local card = button(slot, { Size = UDim2.new(1, 0, 0, h), Position = UDim2.new(1, 40, 0, 0), BackgroundTransparency = 0, ClipsDescendants = true })
	corner(card, 11)
	paint(card, "BackgroundColor3", "card")
	strokeOf(card, "stroke")
	local badge = frame(card, { Position = UDim2.new(0, 12, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 0.8 })
	corner(badge, true)
	paint(badge, "BackgroundColor3", token)
	local dot = frame(badge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 0 })
	corner(dot, true)
	paint(dot, "BackgroundColor3", token)
	text(card, tostring(title), 13, FONT.bold, "text", { Position = UDim2.fromOffset(48, body and 11 or 0), Size = UDim2.new(1, -60, 0, body and 18 or h), TextTruncate = Enum.TextTruncate.AtEnd })
	if body then
		text(card, tostring(body), 11, FONT.reg, "sub", { Position = UDim2.fromOffset(48, 31), Size = UDim2.new(1, -60, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	end
	local bar = frame(card, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2), BackgroundTransparency = 0.2 })
	paint(bar, "BackgroundColor3", token)
	local entry = { slot = slot, card = card, gone = false }
	local function dismiss()
		if entry.gone then return end
		entry.gone = true
		local i = table.find(toasts, entry)
		if i then table.remove(toasts, i) end
		tw(card, 0.3, { Position = UDim2.new(1, 40, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.delay(dur(0.25), function()
			tw(slot, 0.25, { Size = UDim2.new(1, 0, 0, 0) })
			task.delay(dur(0.3) + 0.05, function() slot:Destroy() end)
		end)
	end
	on(card.MouseButton1Click, dismiss)
	table.insert(toasts, entry)
	if #toasts > 5 then
		local first = toasts[1]
		task.defer(function()
			if not first.gone then
				first.gone = true
				table.remove(toasts, table.find(toasts, first) or 1)
				first.slot:Destroy()
			end
		end)
	end
	tw(slot, 0.3, { Size = UDim2.new(1, 0, 0, h) })
	tw(card, 0.5, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Back)
	TweenService:Create(bar, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }):Play()
	task.delay(duration, dismiss)
end

--------------------------------------------------------------------------------
-- Всплывающие списки
--------------------------------------------------------------------------------
local popupLayer = frame(gui, { Name = "Popups", Size = UDim2.fromScale(1, 1), ZIndex = 50 })
local catcher = button(popupLayer, { Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 1 })
function Popup.close()
	local box, owner = Popup.box, Popup.owner
	Popup.box, Popup.owner = nil, nil
	catcher.Visible = false
	if owner and owner.chev then tw(owner.chev.frame, 0.25, { Rotation = 0 }) end
	if owner and owner.stroke then repaint(owner.stroke, "Color", "stroke") end
	if box then
		local w = box.Size.X.Offset
		tw(box, 0.16, { Size = UDim2.fromOffset(w, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.delay(dur(0.17) + 0.02, function() box:Destroy() end)
	end
end
on(catcher.MouseButton1Down, function() Popup.close() end)

function Popup.dropdown(anchor, ctl)
	Popup.close()
	local s = math.max(Mobile.scale, 0.1)
	local absP, absS = anchor.AbsolutePosition-gui.AbsolutePosition, anchor.AbsoluteSize
	local width = math.max(absS.X / s, 170)
	local opts = ctl.options or {}
	local searchable = #opts > 7
	local rowH = UIS.TouchEnabled and 44 or 30
	local visibleRows = math.min(math.max(#opts, 1), 8)
	local searchH = searchable and 40 or 0
	local totalH = visibleRows * rowH + 10 + searchH
	local vp = Mobile.Bounds and Mobile.Bounds()or gui.AbsoluteSize
	width=math.min(width,math.max(60,(vp.X-16)/s))
 visibleRows=math.max(1,math.min(visibleRows,math.floor(((vp.Y-16)/s-10-searchH)/(rowH+2))))
 totalH=math.min(visibleRows*rowH+10+searchH,math.max(44,(vp.Y-16)/s))
 local below = absP.Y + absS.Y + 6 + totalH * s <= vp.Y - 8
	local box = frame(popupLayer, { ZIndex = 2, BackgroundTransparency = 0, ClipsDescendants = true,
		AnchorPoint = Vector2.zero,
		Position = UDim2.fromOffset(math.max(8,math.min(absP.X, vp.X - width * s - 8)), math.clamp(below and(absP.Y+absS.Y+6)or(absP.Y-6-totalH*s),8,math.max(8,vp.Y-totalH*s-8))),
		Size = UDim2.fromOffset(width, 0) })
	new("UIScale", { Scale = s, Parent = box })
	corner(box, 10)
	paint(box, "BackgroundColor3", "card")
	strokeOf(box, "accent", 0.5)
	local q = ""
	local sb
	if searchable then
		local wrap = frame(box, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 30), BackgroundTransparency = 0 })
		corner(wrap, 8)
		paint(wrap, "BackgroundColor3", "elev")
		Icon(wrap, "search", "muted", 12, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
		sb = new("TextBox", { Parent = wrap, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -36, 1, 0), BackgroundTransparency = 1,
			Text = "", PlaceholderText = "Поиск…", Font = FONT.semi, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
		paint(sb, "TextColor3", "text")
		paint(sb, "PlaceholderColor3", "muted")
	end
	local list = new("ScrollingFrame", { Parent = box, Position = UDim2.fromOffset(0, searchH), Size = UDim2.new(1, 0, 1, -searchH),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y })
	paint(list, "ScrollBarImageColor3", "accent")
	padding(list, 5, 5, 5, 5)
	vlist(list, 2)
	local items = {}
	local function build()
		for _, it in ipairs(items) do it:Destroy() end
		items = {}
		local current = get(ctl.key)
		local n = 0
		for i, id in ipairs(ctl.options or {}) do
			local label = tostring(ctl.display(id) or id)
			if q == "" or string.find(lower(label), q, 1, true) then
				n += 1
				local selected = id == current
				local b = button(list, { Size = UDim2.new(1, 0, 0, rowH - 2), BackgroundTransparency = selected and 0 or 1, LayoutOrder = i, ClipsDescendants = true })
				corner(b, 7)
				paint(b, "BackgroundColor3", selected and "accentSoft" or "elev")
				local lt = text(b, label, 12, selected and FONT.bold or FONT.semi, selected and "accent" or "text",
					{ Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
				if selected then Icon(b, "check", "accent", 12, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0) }) end
				if not selected then
					on(b.MouseEnter, function() tw(b, 0.15, { BackgroundTransparency = 0 }) end)
					on(b.MouseLeave, function() tw(b, 0.2, { BackgroundTransparency = 1 }) end)
				end
				on(b.MouseButton1Click, function()
					if ctl.onSelect then ctl.onSelect(id)else set(ctl.key,id)end
					Popup.close()
				end)
				lt.TextTransparency = 1
				lt.Position = UDim2.fromOffset(18, 0)
				tw(lt, 0.25 + math.min(n, 10) * 0.025, { TextTransparency = 0, Position = UDim2.fromOffset(10, 0) })
				items[#items + 1] = b
			end
		end
		if n == 0 then
			items[#items + 1] = text(list, "Ничего не найдено", 12, FONT.reg, "muted", { Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Center })
		end
	end
	build()
	local idx = table.find(opts, get(ctl.key))
	if idx and idx > visibleRows then list.CanvasPosition = Vector2.new(0, (idx - math.floor(visibleRows / 2)) * rowH) end
	if sb then
		on(sb:GetPropertyChangedSignal("Text"), function() q = lower(sb.Text); build() end)
	end
	Popup.box, Popup.owner = box, ctl
	catcher.Visible = true
	tw(box, 0.32, { Size = UDim2.fromOffset(width, totalH) }, Enum.EasingStyle.Quint)
	if ctl.chev then tw(ctl.chev.frame, 0.3, { Rotation = 180 }, Enum.EasingStyle.Back) end
	if ctl.stroke then repaint(ctl.stroke, "Color", "accent") end
end

--------------------------------------------------------------------------------
-- Захват клавиш
--------------------------------------------------------------------------------
local KEYNAMES = { LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl", LeftAlt = "LAlt",
	RightAlt = "RAlt", MouseButton1 = "ЛКМ", MouseButton2 = "ПКМ", MouseButton3 = "СКМ", Return = "Enter", Backquote = "`",
	Insert = "Ins", Delete = "Del", PageUp = "PgUp", PageDown = "PgDn", CapsLock = "Caps", One = "1", Two = "2", Three = "3",
	Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0", Minus = "-", Equals = "=",
	LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'", Comma = ",", Period = ".", Slash = "/", BackSlash = "\\" }
local function keyName(k)
	if type(k) ~= "string" or k == "" or k == "None" or k == "Unknown" or k == "none" then return "—" end
	return KEYNAMES[k] or k
end
local BINDS={{id="bind.unload",title="Выгрузить скрипт",command=true,action="unload"},{id="bind.dribble",title="AutoDribble",toggle="dribble.enabled",mode="bindmode.dribble"},{id="ui.menuKey",title="Открыть меню"},{id="bind.keeper",title="Auto Goalkeeper",toggle="keeper.enabled",mode="bindmode.keeper"},{id="bind.dive",title="Dive Aimbot",toggle="dive.enabled",mode="bindmode.dive"},{id="bind.stamina",title="Бесконечная стамина",toggle="stamina.enabled",mode="bindmode.stamina"}}
local function bindTitle(id)
	for _, b in ipairs(BINDS) do if b.id == id then return b.title end end
	return id
end
function Capture.start(key, chip, done, stroke)
	if Capture.active then Capture.stop() end
	Capture.active = { key = key, chip = chip, done = done, stroke = stroke }
	chip.Text = "• • •"
	if stroke then repaint(stroke, "Color", "accent") end
	task.spawn(function()
		local a = Capture.active
		local flip = false
		while Capture.active == a and alive do
			flip = not flip
			tw(chip, 0.35, { TextTransparency = flip and 0.6 or 0 })
			task.wait(0.4)
		end
		chip.TextTransparency = 0
	end)
end
function Capture.stop()
	local a = Capture.active
	Capture.active = nil
	if a then
		if a.stroke then repaint(a.stroke, "Color", "stroke") end
		a.done()
	end
end
local function assignBind(key, name)
	if name ~= "" then
		for _, b in ipairs(BINDS) do
			if b.id ~= key and values[b.id] == name then
				set(b.id, "")
				toast("Клавиша " .. keyName(name) .. " снята", "warning", "Была назначена: " .. b.title)
			end
		end
	end
	set(key, name)
end
function Capture.handle(input)
	local a = Capture.active
	local t = input.UserInputType
	if t == Enum.UserInputType.Keyboard then
		local k = input.KeyCode
		if k == Enum.KeyCode.Escape then
		elseif k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Delete then assignBind(a.key, "")
		else assignBind(a.key, k.Name) end
	elseif t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3 then
		assignBind(a.key, t.Name)
	elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
	else
		return
	end
	Capture.stop()
end

--------------------------------------------------------------------------------
-- Базовые элементы
--------------------------------------------------------------------------------
local function resetSetting(key)
 if type(key)~='string'then return false end
 local value
 if isPref(key)then value=prefDefaults[key:sub(6)]
 else value=(options.Defaults or{})[key]end
 if value==nil then return false end
 set(key,value)
 if key=='pref:theme'then applyTheme(true)end
 toast('Стандартное значение восстановлено','info',nil,1.5)
 return true
end
local function bindReset(row,key)
 if not key or key:sub(1,5)=='bind.'then return end
 local last=-math.huge
 local function attach(obj)
  if not obj:IsA('GuiObject')then return end
  on(obj.InputBegan,function(input)
   if input.UserInputType==Enum.UserInputType.MouseButton2 and not Capture.active and os.clock()-last>.1 then
    last=os.clock();resetSetting(key)
   end
  end)
 end
 attach(row)
 for _,obj in row:GetDescendants()do attach(obj)end
 on(row.DescendantAdded,attach)
end

local function Switch(parent, key, props)
 props=props or{}
 if UIS.TouchEnabled then
  local hitProps=table.clone(props);hitProps.Size=UDim2.fromOffset(48,48);hitProps.BackgroundTransparency=1
  local hit=button(parent,hitProps)
  on(hit.MouseButton1Click,function()set(key,not get(key))end)
  parent=hit;props={AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5)}
 end
	props.Size = UDim2.fromOffset(32, 18)
	props.BackgroundTransparency = 0
	local track = button(parent, props)
	corner(track, true)
	paint(track, "BackgroundColor3", "track")
	local fill = frame(track, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BackgroundColor3 = WHITE })
	corner(fill, true)
	accentGradient(fill, 0)
	local knob = frame(track, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(12, 12), BackgroundTransparency = 0, ZIndex = 2 })
	corner(knob, true)
	paint(knob, "BackgroundColor3", "sub")
	local glow = new("UIStroke", { Thickness = 0, Transparency = 0.55, Parent = knob })
	paint(glow, "Color", "accent")
	local state
	local function render(v, instant)
		v = v and true or false
		if v == state then return end
		state = v
		local k = instant and 0 or 1
		tw(fill, 0.22 * k, { BackgroundTransparency = v and 0 or 1 })
		tw(knob, 0.34 * k, { Position = v and UDim2.new(1, -15, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }, Enum.EasingStyle.Back)
		tw(glow, 0.3 * k, { Thickness = v and 3 or 0 })
		repaint(knob, "BackgroundColor3", v and "white" or "sub", 0.2 * k)
	end
	on(track.MouseEnter, function() tw(knob, 0.15, { Size = UDim2.fromOffset(13, 13) }) end)
	on(track.MouseLeave, function() tw(knob, 0.2, { Size = UDim2.fromOffset(12, 12) }) end)
	on(track.MouseButton1Click, function() set(key, not get(key)) end)
	watch(key, function(v) render(v) end)
	render(get(key), true)
	return track
end

local function BindChip(parent, key, props)
	props = props or {}
	props.Size = UDim2.fromOffset(0, UIS.TouchEnabled and 44 or 24)
	props.AutomaticSize = Enum.AutomaticSize.X
	props.BackgroundTransparency = 0
	props.Font = FONT.bold
	props.TextSize = 11
	local chip = button(parent, props)
	corner(chip, 6)
	paint(chip, "BackgroundColor3", "elev")
	paint(chip, "TextColor3", "sub")
	local st = strokeOf(chip, "stroke")
	padding(chip, 9, 9, 0, 0)
	new("UISizeConstraint", { MinSize = Vector2.new(UIS.TouchEnabled and 48 or 34, UIS.TouchEnabled and 44 or 24), Parent = chip })
	local function render()
		chip.Text = keyName(get(key))
	end
	on(chip.MouseEnter, function() repaint(chip, "TextColor3", "text", 0.15) end)
	on(chip.MouseLeave, function() repaint(chip, "TextColor3", "sub", 0.2) end)
	on(chip.MouseButton1Click, function() Capture.start(key, chip, render, st) end)
 on(chip.MouseButton2Click,function()
  if key:sub(1,5)~='bind.'then return end
  if Capture.active then Capture.stop()end
  local modeKey='bindmode.'..key:sub(6)
  Popup.dropdown(chip,{key=modeKey,options={'Toggle','Hold','Always','Reset'},display=function(v)return({Toggle='Toggle — нажать',Hold='Hold — удерживать',Always='Без клавиши',Reset='Сбросить клавишу'})[v]or v end,stroke=st,onSelect=function(v)if v=='Reset'then assignBind(key,'');set(modeKey,'Toggle')else set(modeKey,v)end end})
 end)
	watch(key, function()
		if Capture.active and Capture.active.key == key then return end
		render()
	end)
	render()
	return chip
end

local function applyVis(e) e.frame.Visible = e.cond and e.match end
local function makeCtl(entry, ctl)
	ctl = ctl or {}
	ctl.entry = entry
	ctl.frame = entry.frame
	function ctl:showWhen(keys, fn)
		local function upd()
			entry.cond = fn() and true or false
			applyVis(entry)
		end
		for _, k in ipairs(keys) do watch(k, upd) end
		upd()
		return self
	end
	return ctl
end

--------------------------------------------------------------------------------
-- Контейнер настроек (секции и тела карточек)
--------------------------------------------------------------------------------
local Container = {}
Container.__index = Container
function Container:_row(h, searchText)
	self.order += 1
	local row = frame(self.frame, { Size = UDim2.new(1, 0, 0, h or 0), LayoutOrder = self.order })
	if not h then row.AutomaticSize = Enum.AutomaticSize.Y end
	local entry = { frame = row, text = lower(searchText or ""), cond = true, match = true }
	if self.group then table.insert(self.group.rows, entry) end
	return row, entry
end
function Container:sub(title)
	self.order += 1
	local row = frame(self.frame, { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = self.order })
	local pill = frame(row, { Size = UDim2.fromOffset(3, 12), Position = UDim2.new(0, 0, 0, 14), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
	corner(pill, 2)
	accentGradient(pill, 90)
	text(row, title, 11, FONT.bold, "accent", { Position = UDim2.fromOffset(11, 10), Size = UDim2.new(1, -11, 0, 20) })
	local line = frame(row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 20), Size = UDim2.new(0.45, 0, 0, 1), BackgroundTransparency = 0.4 })
	paint(line, "BackgroundColor3", "stroke")
	if self.group then table.insert(self.group.headers, row) end
	return row
end
function Container:label(str)
	local row, entry = self:_row(nil, str)
	text(row, str, 12, FONT.reg, "muted", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true })
	return makeCtl(entry)
end
function Container:custom(h, searchText)
	local row, entry = self:_row(h, searchText)
	return row, makeCtl(entry)
end
function Container:toggle(o)
	local row, entry = self:_row(o.desc and 42 or 30, o.label .. " " .. (o.desc or ""))
 bindReset(row,o.key)
	local hit = button(row, { Size = UDim2.fromScale(1, 1) })
	local lbl = text(row, o.label, 13, FONT.semi, "text", { Size = UDim2.new(1, -60, 0, 18), Position = UDim2.fromOffset(0, o.desc and 4 or 6), TextTruncate = Enum.TextTruncate.AtEnd })
	local description
	if o.desc then description=text(row, o.desc, 11, FONT.reg, "muted", { Size = UDim2.new(1, -60, 0, 14), Position = UDim2.fromOffset(0, 26), TextTruncate = Enum.TextTruncate.AtEnd }) end
	on(hit.MouseButton1Click, function() set(o.key, not get(o.key)) end)
	on(hit.MouseEnter, function() tw(lbl, 0.2, { Position = UDim2.fromOffset(4, lbl.Position.Y.Offset) }) end)
	on(hit.MouseLeave, function() tw(lbl, 0.25, { Position = UDim2.fromOffset(0, lbl.Position.Y.Offset) }) end)
	Switch(row, o.key, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
 Mobile.Reflow(row,function(width,phone)
  local h=Mobile.Wrap(lbl,width-64,phone and 14 or 13);lbl.Position=UDim2.fromOffset(0,6)
  if description then
   description.Position=UDim2.fromOffset(0,h+12)
   h=h+8+Mobile.Wrap(description,width-64,phone and 12 or 11)
  end
  row.Size=UDim2.new(1,0,0,math.max(phone and 48 or 30,h+14))
 end)
	return makeCtl(entry)
end
function Container:slider(o)
	local mul = o.mul or 1
	local step = o.step or 1
	local min, max = o.min, o.max
	local dec = decimals(step)
	local suffix = o.suffix or ""
	local row, entry = self:_row(46, o.label)
 bindReset(row,o.key)
	local label=text(row, o.label, 13, FONT.semi, "text", { Size = UDim2.new(1, -96, 0, 18), Position = UDim2.fromOffset(0, 5), TextTruncate = Enum.TextTruncate.AtEnd })
	local box = new("TextBox", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 1), Size = UDim2.fromOffset(84, 24),
		BackgroundTransparency = 0, Font = FONT.bold, TextSize = 12, ClearTextOnFocus = false, Text = "", TextXAlignment = Enum.TextXAlignment.Center })
	corner(box, 6)
	paint(box, "BackgroundColor3", "elev")
	paint(box, "TextColor3", "accent")
	local bs = strokeOf(box, "stroke")
	local track = frame(row, { Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 0 })
	corner(track, true)
	local fill = frame(track, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
	corner(fill, true)
	if o.hue then
		track.BackgroundColor3 = WHITE
		local keys = {}
		for i = 0, 6 do keys[#keys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 0.62, 1)) end
		new("UIGradient", { Color = ColorSequence.new(keys), Parent = track })
		fill.Visible = false
	else
		paint(track, "BackgroundColor3", "track")
		accentGradient(fill, 0)
	end
	local knob = frame(track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 0, BackgroundColor3 = WHITE, ZIndex = 3 })
	corner(knob, true)
	local ks = new("UIStroke", { Thickness = 2, Parent = knob })
	paint(ks, "Color", "accent")
	local hit = button(row, { Position = UDim2.new(0, -6, 0, 24), Size = UDim2.new(1, 12, 0, 26), ZIndex = 4 })
	local current = 0
	local function fmt(v)
		local d = v * mul
		if o.format then return o.format(d) end
		return string.format("%." .. dec .. "f", d) .. suffix
	end
	local function render(v, instant)
		v = tonumber(v) or (min / mul)
		current = v
		local t = (max == min) and 0 or clamp((v * mul - min) / (max - min), 0, 1)
		tw(fill, instant and 0 or 0.14, { Size = UDim2.fromScale(t, 1) })
		tw(knob, instant and 0 or 0.14, { Position = UDim2.fromScale(t, 0.5) })
		if not box:IsFocused() then box.Text = fmt(v) end
	end
	local function commit(display)
		display = clamp(snap(display, step), min, max)
		local stored = display / mul
		if mul ~= 1 then stored = math.floor(stored * 1e6 + 0.5) / 1e6 end
		if step >= 1 and mul == 1 then stored = math.floor(stored + 0.5) end
		set(o.key, stored)
	end
	local dragging = false
	local ownerInput, dragEpoch
	local function stopDrag()
		if not dragging then return end
		dragging, ownerInput, dragEpoch = false, nil, nil
		tw(knob, 0.25, { Size = UDim2.fromOffset(14, 14) }, Enum.EasingStyle.Back)
	end
	local function canDrag()
		if not alive or not Win.visible or dragEpoch ~= nil and dragEpoch ~= pointerEpoch then return false end
		local parent = row
		while parent and parent ~= gui do
			if parent:IsA('GuiObject') and not parent.Visible then return false end
			parent = parent.Parent
		end
		return parent == gui
	end
	local function fromX(x)
		local a = track.AbsolutePosition.X
		local w = math.max(1, track.AbsoluteSize.X)
		return min + (max - min) * clamp((x - a) / w, 0, 1)
	end
	on(hit.InputBegan, function(input)
		if not isClick(input) then return end
		if dragging and not canDrag() then stopDrag() end
		if dragging or not canDrag() then return end
		dragging, ownerInput, dragEpoch = true, input, pointerEpoch
		Popup.close()
		tw(knob, 0.15, { Size = UDim2.fromOffset(19, 19) }, Enum.EasingStyle.Back)
		commit(fromX(input.Position.X))
	end)
	on(UIS.InputChanged, function(input)
		if not dragging then return end
		if not canDrag() then stopDrag(); return end
		local ownedTouch = ownerInput.UserInputType == Enum.UserInputType.Touch and input == ownerInput
		local ownedMouse = ownerInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement
		if ownedTouch or ownedMouse then commit(fromX(input.Position.X)) end
	end)
	on(UIS.InputEnded, function(input)
		if dragging and (input == ownerInput or ownerInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1) then stopDrag() end
	end)
	on(UIS.WindowFocusReleased, stopDrag)
	on(hit.MouseEnter, function() if not dragging then tw(knob, 0.15, { Size = UDim2.fromOffset(16, 16) }) end end)
	on(hit.MouseLeave, function() if not dragging then tw(knob, 0.2, { Size = UDim2.fromOffset(14, 14) }) end end)
	on(box.Focused, function()
		repaint(bs, "Color", "accent")
		box.Text = string.format("%." .. dec .. "f", current * mul)
	end)
	on(box.FocusLost, function()
		repaint(bs, "Color", "stroke")
		local s = box.Text:gsub(",", ".")
		s = s:gsub("[^%d%.%-]", "")
		local n = tonumber(s)
		if n then commit(n) end
		box.Text = fmt(get(o.key) or current)
	end)
	watch(o.key, function(v) render(v) end)
	render(get(o.key), true)
 Mobile.Reflow(row,function(width,phone)
  local h=Mobile.Wrap(label,width-96,phone and 14 or 13)
  local y=math.max(phone and 44 or 32,h+12)
  box.Size=UDim2.fromOffset(84,phone and 36 or 24);box.TextSize=phone and 14 or 12
  track.Position=UDim2.fromOffset(0,y)
  hit.Position=UDim2.new(0,-6,0,y-16);hit.Size=UDim2.new(1,12,0,phone and 40 or 26)
  row.Size=UDim2.new(1,0,0,y+(phone and 26 or 14))
 end)
	local ctl = makeCtl(entry)
	function ctl:SetRange(a, b)
		min, max = a, b
		render(get(o.key), true)
	end
	return ctl
end
function Container:dropdown(o)
	local width = o.width or 210
	local row, entry = self:_row(40, o.label)
 bindReset(row,o.key)
	local label=text(row, o.label, 13, FONT.semi, "text", { Size = UDim2.new(1, -width - 12, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	local sel = button(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(width, 30), BackgroundTransparency = 0, ClipsDescendants = true })
	corner(sel, 8)
	paint(sel, "BackgroundColor3", "elev")
	local st = strokeOf(sel, "stroke")
	local val = text(sel, "", 12, FONT.semi, "text", { Position = UDim2.fromOffset(11, 0), Size = UDim2.new(1, -36, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	local chev = Icon(sel, "chevron", "sub", 14, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0) })
	local ctl = makeCtl(entry, { options = o.options or {}, display = o.display or tostring, key = o.key, chev = chev, stroke = st })
	local function render()
		local v = get(o.key)
		val.Text = tostring(ctl.display(v) or v)
	end
	function ctl:SetOptions(list)
		self.options = list or {}
		render()
		if Popup.owner == self then Popup.close() end
	end
	ctl.render = render
	on(sel.MouseEnter, function() if Popup.owner ~= ctl then repaint(st, "Color", "accent", 0.15) end end)
	on(sel.MouseLeave, function() if Popup.owner ~= ctl then repaint(st, "Color", "stroke", 0.2) end end)
	on(sel.MouseButton1Click, function()
		ripple(sel)
		if Popup.owner == ctl then Popup.close() else Popup.dropdown(sel, ctl) end
	end)
	watch(o.key, function()
		render()
		val.TextTransparency = 0.6
		tw(val, 0.3, { TextTransparency = 0 })
	end)
 Mobile.Reflow(row,function(rowWidth,phone)
  if phone then
   local h=Mobile.Wrap(label,rowWidth,14);label.Position=UDim2.fromOffset(0,4)
   sel.AnchorPoint=Vector2.zero;sel.Position=UDim2.fromOffset(0,h+12);sel.Size=UDim2.new(1,0,0,42)
   val.TextSize=14;row.Size=UDim2.new(1,0,0,h+62)
  else
   local w=math.min(width,rowWidth*.5);local h=Mobile.Wrap(label,rowWidth-w-12,13)
   sel.AnchorPoint=Vector2.new(1,.5);sel.Position=UDim2.new(1,0,.5,0);sel.Size=UDim2.fromOffset(w,30)
   row.Size=UDim2.new(1,0,0,math.max(40,h+8));val.TextSize=12
  end
 end)
	render()
	return ctl
end
function Container:keybind(o)
	local row, entry = self:_row(30, o.label)
 bindReset(row,o.key)
	local label=text(row, o.label, 13, FONT.semi, "text", { Size = UDim2.new(1, -110, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	BindChip(row, o.key, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
 Mobile.Reflow(row,function(width,phone)
  local h=Mobile.Wrap(label,width-110,phone and 14 or 13)
  label.Position=UDim2.fromOffset(0,6);row.Size=UDim2.new(1,0,0,math.max(UIS.TouchEnabled and 48 or 30,h+12))
 end)
	return makeCtl(entry)
end
local function styledButton(parent, o, props)
	props = props or {}
	props.BackgroundTransparency = 0
	props.BackgroundColor3 = WHITE
	props.ClipsDescendants = true
	local b = button(parent, props)
	corner(b, 9)
	local token = "text"
	local st
	if o.style == "primary" then
		accentGradient(b, 0)
		token = "onAccent"
	elseif o.style == "danger" then
		paint(b, "BackgroundColor3", "bad")
		b.BackgroundTransparency = 0.82
		token = "bad"
		st = strokeOf(b, "bad", 0.5)
	else
		paint(b, "BackgroundColor3", "elev")
		st = strokeOf(b, "stroke")
	end
	local lbl = text(b, o.text, o.size or 13, FONT.bold, token, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
	local shine = frame(b, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BackgroundColor3 = WHITE, ZIndex = 2 })
	on(b.MouseEnter, function()
		tw(shine, 0.2, { BackgroundTransparency = 0.92 })
		if st then repaint(st, "Color", o.style == "danger" and "bad" or "accent", 0.15) end
	end)
	on(b.MouseLeave, function()
		tw(shine, 0.25, { BackgroundTransparency = 1 })
		if st then repaint(st, "Color", o.style == "danger" and "bad" or "stroke", 0.2) end
	end)
	local armed = false
	on(b.MouseButton1Click, function()
		ripple(b)
		if o.confirm and not armed then
			armed = true
			lbl.Text = o.confirm
			task.delay(3, function() if armed then armed = false; lbl.Text = o.text end end)
			return
		end
		armed = false
		lbl.Text = o.text
		if o.callback then
			local ok, err = pcall(o.callback)
			if not ok then toast("Ошибка", "error", tostring(err)) end
		end
	end)
	return b, lbl
end
function Container:button(o)
	local row, entry = self:_row(42, o.text)
	local b, lbl = styledButton(row, o, { Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 3) })
	return makeCtl(entry, { button = b, label = lbl })
end
function Container:buttons(list)
	local searchText = ""
	for _, o in ipairs(list) do searchText = searchText .. " " .. o.text end
	local row, entry = self:_row(42, searchText)
	local layout=hlist(row,8)
 local buttons={}
	local n = #list
	for i, o in ipairs(list) do
		buttons[#buttons+1]=styledButton(row, o, { Size = UDim2.new(1 / n, -(8 * (n - 1)) / n, 0, 36), LayoutOrder = i })
	end
 Mobile.Reflow(row,function(_,phone)
  layout.FillDirection=phone and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
  for _,button in ipairs(buttons)do button.Size=phone and UDim2.new(1,0,0,44)or UDim2.new(1/n,-(8*(n-1))/n,0,36)end
  row.Size=UDim2.new(1,0,0,phone and n*44+math.max(0,n-1)*8 or 42)
 end)
	return makeCtl(entry)
end
function Container:input(o)
	local h = o.multiline and 84 or 40
	local row, entry = self:_row(h, o.label or o.placeholder)
	local width = o.label and (o.width or 220) or nil
	if o.label then text(row, o.label, 13, FONT.semi, "text", { Size = UDim2.new(1, -width - 12, 0, 40) }) end
	local wrap = frame(row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 5), BackgroundTransparency = 0,
		Size = width and UDim2.fromOffset(width, h - 10) or UDim2.new(1, 0, 0, h - 10) })
	corner(wrap, 8)
	paint(wrap, "BackgroundColor3", "elev")
	local st = strokeOf(wrap, "stroke")
	local box = new("TextBox", { Parent = wrap, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), BackgroundTransparency = 1,
		Text = o.text or "", PlaceholderText = o.placeholder or "", Font = FONT.semi, TextSize = 12, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, MultiLine = o.multiline or false, TextWrapped = o.multiline or false,
		TextYAlignment = o.multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center, ClipsDescendants = true })
	if o.multiline then box.Position = UDim2.fromOffset(10, 8); box.Size = UDim2.new(1, -20, 1, -16) end
	paint(box, "TextColor3", "text")
	paint(box, "PlaceholderColor3", "muted")
	on(box.Focused, function() repaint(st, "Color", "accent") end)
	on(box.FocusLost, function() repaint(st, "Color", "stroke") end)
	return box, makeCtl(entry)
end

--------------------------------------------------------------------------------
-- Окно
--------------------------------------------------------------------------------
local SIDE_W, TOP_H = 168, 54
local W = clamp(tonumber(prefs.winW) or 780, 660, 1200)
local H = clamp(tonumber(prefs.winH) or 520, 420, 860)
local holder = frame(gui, { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(W, H), ZIndex = 10, Visible = false })
if type(prefs.winPos) == "table" and #prefs.winPos == 4 then
	holder.Position = UDim2.new(prefs.winPos[1], prefs.winPos[2], prefs.winPos[3], prefs.winPos[4])
else
	holder.Position = UDim2.fromScale(0.5, 0.5)
end
Win.scale = new("UIScale", { Scale = prefs.scale, Parent = holder })
local glows = {}
for i, spec in ipairs({ { 6, 0.86 }, { 14, 0.93 }, { 26, 0.97 } }) do
	local g = frame(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, spec[1] * 2, 1, spec[1] * 2), BackgroundTransparency = 1, BackgroundColor3 = WHITE, ZIndex = 1 })
	corner(g, 13 + spec[1])
	accentGradient(g, 45)
	glows[i] = { g, spec[2] }
end
local ring = frame(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 2, 1, 2), BackgroundTransparency = 1, BackgroundColor3 = WHITE, ZIndex = 2 })
corner(ring, 13)
local ringGrad = accentGradient(ring, 0, "ring")
local body = new("CanvasGroup", { Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 3 })
corner(body, 12)
paint(body, "BackgroundColor3", "bg")
local function applyGlow()
	ringGrad.Enabled = prefs.glow
	if prefs.glow then
		painted[ring] = nil
		ring.BackgroundColor3 = WHITE
	else
		paint(ring, "BackgroundColor3", "stroke")
	end
	for _, g in ipairs(glows) do g[1].Visible = prefs.glow end
end
applyGlow()

-- Боковая панель
local side = frame(body, { Size = UDim2.new(0, SIDE_W, 1, 0), BackgroundTransparency = 0 })
paint(side, "BackgroundColor3", "side")
do
	local d = frame(side, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundTransparency = 0 })
	paint(d, "BackgroundColor3", "stroke")
end
local logo = frame(side, { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
corner(logo, 11)
accentGradient(logo, 45)
text(logo, "F", 20, FONT.black, "onAccent", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
local logoGlow = new("UIStroke", { Thickness = 0, Transparency = 0.5, Parent = logo })
paint(logoGlow, "Color", "accent")
local brand = text(side, "Forbidden Viki", 15, FONT.black, "white", { Position = UDim2.fromOffset(56, 15), Size = UDim2.new(1, -60, 0, 22) })
paint(brand, "TextColor3", "text")
local brandSub=text(side, "Вратарь / R80", 11, FONT.semi, "muted", { Position = UDim2.fromOffset(56, 36), Size = UDim2.new(1, -74, 0, 16) })

local nav = new("ScrollingFrame", { Parent = side, Position = UDim2.fromOffset(10, 72), Size = UDim2.new(1, -20, 1, -144),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y })
local indicator = frame(nav, { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 0 })
corner(indicator, 9)
paint(indicator, "BackgroundColor3", "accentSoft")
local indBar = frame(indicator, { Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(3, 18), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
corner(indBar, 2)
accentGradient(indBar, 90)

local user = frame(side, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -20, 0, 56), BackgroundTransparency = 0 })
corner(user, 11)
paint(user, "BackgroundColor3", "card")
strokeOf(user, "stroke")
local avatar = new("ImageLabel", { Parent = user, Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(34, 34),
	BackgroundTransparency = 0, Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=48&h=48" })
corner(avatar, true)
paint(avatar, "BackgroundColor3", "elev")
local onlineDot = frame(user, { Position = UDim2.fromOffset(36, 34), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 0, ZIndex = 3 })
corner(onlineDot, true)
paint(onlineDot, "BackgroundColor3", "good")
strokeOf(onlineDot, "card", 0, 2)
text(user, LP.DisplayName, 12, FONT.bold, "text", { Position = UDim2.fromOffset(54, 11), Size = UDim2.new(1, -60, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
local userState = text(user, "", 11, FONT.reg, "sub", { Position = UDim2.fromOffset(54, 28), Size = UDim2.new(1, -60, 0, 15), TextTruncate = Enum.TextTruncate.AtEnd })
local function renderMaster(v)
	if v == nil then v = true end
	repaint(onlineDot, "BackgroundColor3", v and "good" or "warn", 0.3)
	userState.Text = v and "Автоматика активна" or "Автоматика на паузе"
end
watch("master.enabled", renderMaster)
renderMaster(get("master.enabled"))

-- Основная область
local main = frame(body, { Position = UDim2.fromOffset(SIDE_W, 0), Size = UDim2.new(1, -SIDE_W, 1, 0) })
local top = frame(main, { Size = UDim2.new(1, 0, 0, TOP_H), BackgroundTransparency = 1 })
local dragHit = button(top, { Size = UDim2.fromScale(1, 1) })
local titleL = text(top, "", 19, FONT.bold, "text", { Position = UDim2.fromOffset(22, 13), Size = UDim2.new(1, -340, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd })
local subL = text(top, "", 12, FONT.reg, "muted", { Position = UDim2.fromOffset(22, 38), Size = UDim2.new(1, -340, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
local search = frame(top, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -88, 0.5, 0), Size = UDim2.fromOffset(200, 34), BackgroundTransparency = 0 })
corner(search, 9)
paint(search, "BackgroundColor3", "elev")
local searchStroke = strokeOf(search, "stroke")
local searchIcon = Icon(search, "search", "muted", 14, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0) })
local sbox = new("TextBox", { Parent = search, Position = UDim2.fromOffset(33, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1,
	Text = "", PlaceholderText = "Поиск настроек…", Font = FONT.semi, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
paint(sbox, "TextColor3", "text")
paint(sbox, "PlaceholderColor3", "muted")
on(sbox.Focused, function()
	repaint(searchStroke, "Color", "accent")
	searchIcon:setToken("accent")
	if not Mobile.compact then tw(search, 0.3, { Size = UDim2.fromOffset(250, 34) })end
end)
on(sbox.FocusLost, function()
	repaint(searchStroke, "Color", "stroke")
	searchIcon:setToken("muted")
	if not Mobile.compact and sbox.Text == "" then tw(search, 0.3, { Size = UDim2.fromOffset(200, 34) }) end
end)
local function winButton(iconName, x, cb, danger)
	local b = button(top, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1 })
	corner(b, 8)
	paint(b, "BackgroundColor3", danger and "bad" or "elev")
	local ic = Icon(b, iconName, "sub", 13, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	on(b.MouseEnter, function()
		tw(b, 0.15, { BackgroundTransparency = danger and 0.15 or 0 })
		ic:setToken(danger and "white" or "text", 0.15)
		tw(ic.frame, 0.3, { Rotation = danger and 90 or 0 }, Enum.EasingStyle.Back)
	end)
	on(b.MouseLeave, function()
		tw(b, 0.2, { BackgroundTransparency = 1 })
		ic:setToken("sub", 0.2)
		tw(ic.frame, 0.3, { Rotation = 0 })
	end)
	on(b.MouseButton1Click, cb)
	return b
end
local topDivider
do
	topDivider = frame(main, { Position = UDim2.fromOffset(0, TOP_H), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0 })
	paint(topDivider, "BackgroundColor3", "stroke")
end
local pageHost = frame(main, { Position = UDim2.fromOffset(0, TOP_H + 1), Size = UDim2.new(1, 0, 1, -TOP_H - 1), ClipsDescendants = true })
local cover = frame(pageHost, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Visible = false })
paint(cover, "BackgroundColor3", "bg")

local grip = button(holder, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(16, 16), ZIndex = 30 })
for i = 0, 2 do
	for j = 0, i do
		local d = frame(grip, { Position = UDim2.fromOffset(12 - j * 4, 12 - (i - j) * 4), Size = UDim2.fromOffset(2, 2), BackgroundTransparency = 0.3 })
		paint(d, "BackgroundColor3", "muted")
	end
end

local blur
local function setBlur(onState)
	if onState and prefs.blur then
		if not blur or not blur.Parent then
			blur = Instance.new("BlurEffect")
			blur.Name = "ForbiddenBlur"
			blur.Size = 0
			blur.Parent = Lighting
		end
		tw(blur, 0.4, { Size = 14 })
	elseif blur then
		tw(blur, 0.3, { Size = 0 })
	end
end

local showToken = 0
function Win.show()
	if not alive then return end
	pointerEpoch += 1
	if API.ReleaseHeld then API.ReleaseHeld() end
	showToken += 1
	Win.visible = true
	updateFloatingMenu()
	holder.Visible = true
	Win.scale.Scale = Mobile.scale * 0.96
	tw(Win.scale, 0.22, { Scale = Mobile.scale }, Enum.EasingStyle.Quint)
	tw(body, 0.3, { GroupTransparency = 0 })
	tw(ring, 0.4, { BackgroundTransparency = 0 })
	for _, g in ipairs(glows) do tw(g[1], 0.5, { BackgroundTransparency = g[2] }) end
	setBlur(true)
end
function Win.hide()
	pointerEpoch += 1
	showToken += 1
	local my = showToken
	Win.visible = false
	Mobile.CloseDrawer()
	updateFloatingMenu()
	Popup.close()
	if Capture.active then Capture.stop() end
	tw(Win.scale, 0.22, { Scale = Mobile.scale * 0.96 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	tw(body, 0.2, { GroupTransparency = 1 })
	tw(ring, 0.2, { BackgroundTransparency = 1 })
	for _, g in ipairs(glows) do tw(g[1], 0.2, { BackgroundTransparency = 1 }) end
	setBlur(false)
	task.delay(dur(0.22) + 0.02, function()
		if showToken == my and not Win.visible then holder.Visible = false end
	end)
end
function Win.toggle()
	if Win.visible then Win.hide() else Win.show() end
end
function Win.setMinimized(v)
	pointerEpoch += 1
	Win.minimized = v
	Popup.close()
	local h = v and TOP_H or H
	tw(holder, 0.4, { Size = UDim2.fromOffset(W, h) }, Enum.EasingStyle.Quint)
	grip.Visible = not v
end
local closeButton=winButton("close", -14, function() Win.hide() end, true)
local minimizeButton=winButton("minus", -50, function() Win.setMinimized(not Win.minimized) end)

draggable(dragHit, holder, function()
	local p = holder.Position
	prefs.winPos = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }
	savePrefs()
end,function()return not Mobile.compact end)
on(dragHit.InputBegan, function(input) if isClick(input) then Popup.close() end end)
do
	local resizing, startPos, startSize, startHolderPos = false, nil, nil, nil
	on(grip.InputBegan, function(input)
		if not isClick(input) then return end
		resizing = true
		startPos, startSize, startHolderPos = input.Position, Vector2.new(W, H), holder.Position
		Popup.close()
		local c
		c = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				resizing = false
				c:Disconnect()
				if Mobile.compact then Mobile.Resized()else prefs.winW,prefs.winH=W,H end
				if not Mobile.compact then
                local p=holder.Position;prefs.winPos={p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset}
                end
				savePrefs()
			end
		end)
	end)
	on(UIS.InputChanged, function(input)
		if not resizing then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local s = math.max(Win.scale.Scale, 0.1)
		local d = input.Position - startPos
		local maxW=Mobile.layout and Mobile.layout.maxWidth or 1200
		local nw = clamp(startSize.X + d.X / s,math.min(Mobile.compact and 260 or 660,maxW),maxW)
		local maxH=Mobile.layout and Mobile.layout.maxHeight or 860
		local nh = clamp(startSize.Y + d.Y / s,math.min(Mobile.compact and 180 or 420,maxH),maxH)
		W, H = math.floor(nw), math.floor(nh)
		holder.Size = UDim2.fromOffset(W, H)
		local dx, dy = (W - startSize.X) * s / 2, (H - startSize.Y) * s / 2
		holder.Position = UDim2.new(startHolderPos.X.Scale, startHolderPos.X.Offset + dx, startHolderPos.Y.Scale, startHolderPos.Y.Offset + dy)
	end)
end

--------------------------------------------------------------------------------
-- Страницы, навигация, поиск
--------------------------------------------------------------------------------
local function Page(id, title, subtitle, icon, group)
	local scroll = new("ScrollingFrame", { Parent = pageHost, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false, ScrollBarImageTransparency = 0.3 })
	paint(scroll, "ScrollBarImageColor3", "accent")
	padding(scroll, 10, 14, 10, 14)
	vlist(scroll, 8)
	local page = { id = id, title = title, subtitle = subtitle, icon = icon, group = group, scroll = scroll, groups = {}, order = 0 }
	function page:next()
		self.order += 1
		return self.order
	end
	on(scroll:GetPropertyChangedSignal("CanvasPosition"), function() if Popup.box then Popup.close() end end)
	Pages[id] = page
	table.insert(PageOrder, page)
	return page
end
local function newGroup(page, frameObj, title, isCard)
	local g = { frame = frameObj, title = lower(title or ""), rows = {}, headers = {}, isCard = isCard }
	table.insert(page.groups, g)
	return g
end
local function Section(page, title, desc)
	local card = frame(page.scroll, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0, LayoutOrder = page:next() })
	corner(card, 12)
	paint(card, "BackgroundColor3", "card")
	strokeOf(card, "stroke")
	padding(card, 16, 16, 14, 12)
	vlist(card, 2)
	local head = frame(card, { Size = UDim2.new(1, 0, 0, desc and 38 or 24), LayoutOrder = 0 })
	text(head, title, 14, FONT.bold, "text", { Size = UDim2.new(1, 0, 0, 18) })
	if desc then text(head, desc, 11, FONT.reg, "muted", { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd }) end
	local bodyF = frame(card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	vlist(bodyF, 2)
	local g = newGroup(page, card, title, false)
	local c = setmetatable({ frame = bodyF, page = page, group = g, order = 0, card = card }, Container)
	return c
end

local FEATURES={
 keeper={bind="bind.keeper",title="Auto Goalkeeper",toggle="keeper.enabled",icon="shield",page="goalkeeper"},
 dive={bind="bind.dive",title="Dive Aimbot",toggle="dive.enabled",icon="target",page="goalkeeper"},
 dribble={bind="bind.dribble",title="AutoDribble",toggle="dribble.enabled",icon="shield",page="movement"},
 stamina={bind="bind.stamina",title="Бесконечная стамина",toggle="stamina.enabled",icon="plus",page="movement"}}
local FEATURE_ORDER={"keeper","dive","stamina","dribble"}
local treeBranches={}
local branchFor={keeper='Вратарь',dive='Ручной Dive',stamina='Стамина',dribble='AutoDribble'}
local function treeBranch(page,id)
 local title=branchFor[id]or'Настройки'
 local key=page.id..title
 if treeBranches[key]then return treeBranches[key]end
 local outer=frame(page.scroll,{Name='TreeBranch',Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=page:next()})
 vlist(outer,2)
 local head=button(outer,{Name='BranchHeader',Size=UDim2.new(1,0,0,28),LayoutOrder=0})
 local arrow=Icon(head,'chevron','sub',12,{Position=UDim2.fromOffset(0,8)})
 text(head,title,12,FONT.bold,'text',{Position=UDim2.fromOffset(22,0),Size=UDim2.new(1,-22,1,0)})
 local children=frame(outer,{Name='Children',Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=1})
 padding(children,14,0,0,2);vlist(children,2)
 prefs.tree=prefs.tree or{}
 local opened=prefs.tree[key]~=false
 local function render()children.Visible=opened;arrow.frame.Rotation=opened and 180 or 90 end
 on(head.MouseButton1Click,function()opened=not opened;prefs.tree[key]=opened;render();savePrefs()end)
 render()
 local branch={frame=outer,children=children,showSearch=function(searching)children.Visible=searching or opened end}
 treeBranches[key]=branch
 return branch
end
local function FeatureCard(page, id)
	local def = FEATURES[id]
	local card = frame(treeBranch(page,id).children, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0, LayoutOrder = page:next() })
	corner(card, 12)
	paint(card, "BackgroundColor3", "card")
	local cst = strokeOf(card, "stroke")
	vlist(card, 0)
	local header = button(card, { Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 1 })
	local badge = frame(header, { Position = UDim2.new(0, 14, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 0 })
	corner(badge, 8)
	paint(badge, "BackgroundColor3", "accentSoft")
	local badgeFill = frame(badge, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BackgroundColor3 = WHITE })
	corner(badgeFill, 8)
	accentGradient(badgeFill, 45)
	local ic = Icon(badge, def.icon, "accent", 14, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	local titleT = text(header, def.title, 12, FONT.bold, "text", { Position = UDim2.fromOffset(50, 7), Size = UDim2.new(1, -188, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
	local dot = frame(header, { Position = UDim2.fromOffset(50, 34), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 0 })
	corner(dot, true)
	paint(dot, "BackgroundColor3", "muted")
	local status = text(header, def.desc or "", 11, FONT.reg, "sub", { Position = UDim2.fromOffset(60, 26), Size = UDim2.new(1, -186, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	local right = frame(header, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(124, 26) })
	hlist(right, 7, Enum.VerticalAlignment.Center, Enum.HorizontalAlignment.Right)
	if def.bind then BindChip(right, def.bind, { LayoutOrder = 1 }) end
	if def.toggle then Switch(right, def.toggle, { LayoutOrder = 2 }) end
	local chevHolder = frame(right, { Size = UDim2.fromOffset(22, 22), LayoutOrder = 3 })
	local chev = Icon(chevHolder, "chevron", "sub", 16, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	local clip = frame(card, { Size = UDim2.new(1, 0, 0, 0), ClipsDescendants = true, LayoutOrder = 2 })
	local content = frame(clip, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	padding(content, 12, 12, 0, 9)
	vlist(content, 2)
	local divider = frame(content, { Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, LayoutOrder = 0 })
	paint(divider, "BackgroundColor3", "stroke")

 Mobile.Reflow(header,function(width,phone)
  if phone then
   local th=Mobile.Wrap(titleT,width-64,15);titleT.Position=UDim2.fromOffset(50,7)
   local sh=Mobile.Wrap(status,width-74,12);status.Position=UDim2.fromOffset(60,th+14)
   dot.Position=UDim2.fromOffset(50,th+22)
   local height=th+sh+72;header.Size=UDim2.new(1,0,0,height)
   right.AnchorPoint=Vector2.new(1,0);right.Position=UDim2.new(1,-12,0,height-48);right.Size=UDim2.new(1,-24,0,44)
   chevHolder.Size=UDim2.fromOffset(32,40)
  else
   header.Size=UDim2.new(1,0,0,52);titleT.TextWrapped=false;titleT.TextSize=14;titleT.Size=UDim2.new(1,-190,0,22)
   status.TextWrapped=false;status.Size=UDim2.new(1,-186,0,16);status.Position=UDim2.fromOffset(60,26);dot.Position=UDim2.fromOffset(50,34)
   right.AnchorPoint=Vector2.new(1,.5);right.Position=UDim2.new(1,-14,.5,0);right.Size=UDim2.fromOffset(124,26)
  end
 end)
	local open = prefs.open[id] == true
	local animToken = 0
	local tempOpened = false
	local function setOpen(state, instant, nosave)
		open = state
		if not nosave then
			prefs.open[id] = state or nil
			savePrefs()
		end
		animToken += 1
		local my = animToken
		tw(chev.frame, instant and 0 or 0.35, { Rotation = state and 180 or 0 }, Enum.EasingStyle.Back)
		chev:setToken(state and "accent" or "sub", instant and 0 or 0.2)
		local sc = math.max(Win.scale.Scale, 0.05)
		if instant or prefs.reduced then
			clip.AutomaticSize = state and Enum.AutomaticSize.Y or Enum.AutomaticSize.None
			clip.Size = UDim2.new(1, 0, 0, 0)
			return
		end
		if state then
			local h = content.AbsoluteSize.Y / sc
			clip.AutomaticSize = Enum.AutomaticSize.None
			clip.Size = UDim2.new(1, 0, 0, 0)
			tw(clip, 0.42, { Size = UDim2.new(1, 0, 0, h) }, Enum.EasingStyle.Quint)
			task.delay(dur(0.42) + 0.02, function()
				if my == animToken and open then
					clip.AutomaticSize = Enum.AutomaticSize.Y
					clip.Size = UDim2.new(1, 0, 0, 0)
				end
			end)
		else
			local cur = clip.AbsoluteSize.Y / sc
			clip.AutomaticSize = Enum.AutomaticSize.None
			clip.Size = UDim2.new(1, 0, 0, cur)
			tw(clip, 0.32, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quint)
		end
	end
	on(header.MouseButton1Click, function()
		tempOpened = false
		setOpen(not open)
	end)
	on(header.MouseEnter, function()
		tw(card, 0.2, { BackgroundColor3 = P.cardHover })
		tw(titleT, 0.25, { Position = UDim2.fromOffset(52, 7) })
	end)
	on(header.MouseLeave, function()
		tw(card, 0.25, { BackgroundColor3 = P.card })
		tw(titleT, 0.25, { Position = UDim2.fromOffset(50, 7) })
	end)
	local function renderEnabled(v, instant)
		local k = instant and 0 or 1
		tw(badgeFill, 0.3 * k, { BackgroundTransparency = v and 0 or 1 })
		ic:setToken(v and "onAccent" or "accent", 0.3 * k)
		repaint(cst, "Color", v and "accent" or "stroke", 0.3 * k)
		tw(cst, 0.3 * k, { Transparency = v and 0.5 or 0 })
		if v and not instant then
			badge.Rotation = -12
			tw(badge, 0.5, { Rotation = 0 }, Enum.EasingStyle.Back)
		end
	end
	if def.toggle then
		watch(def.toggle, function(v) renderEnabled(v) end)
		renderEnabled(get(def.toggle), true)
	end
	local obj = { frame = card, id = id }
	function obj:setStatus(t, tone)
		status.Text = tostring(t or def.desc or "")
        for _,update in ipairs(Mobile.rows)do update()end
		repaint(dot, "BackgroundColor3", toneToken(tone), 0.25)
		repaint(status, "TextColor3", (tone == "warning" or tone == "error") and toneToken(tone) or "sub", 0.25)
	end
	function obj:setOpen(v) setOpen(v and true or false) end
	Cards[id] = obj
	onStatus(id, function(t, tone) obj:setStatus(t, tone) end)
	local g = newGroup(page, card, def.title, true)
	function g.searchOpen(flag)
		if flag then
			if not open then tempOpened = true; setOpen(true, false, true) end
		elseif tempOpened then
			tempOpened = false
			setOpen(false, false, true)
		end
	end
	setOpen(open, true, true)
	return obj, setmetatable({ frame = content, page = page, group = g, order = 0, card = card }, Container)
end

local currentPage
local function applySearch(page, q)
 for _,branch in pairs(treeBranches)do branch.showSearch(q~="")end
	if not page then return end
	for _, g in ipairs(page.groups) do
		local titleHit = q ~= "" and string.find(g.title, q, 1, true) ~= nil
		local any = false
		for _, r in ipairs(g.rows) do
			r.match = q == "" or titleHit or (r.text ~= "" and string.find(r.text, q, 1, true) ~= nil)
			if r.match and r.cond then any = true end
			applyVis(r)
		end
		for _, h in ipairs(g.headers) do h.Visible = q == "" or titleHit end
		g.frame.Visible = q == "" or titleHit or any
		if g.searchOpen then g.searchOpen(q ~= "" and (any or titleHit)) end
	end
end
on(sbox:GetPropertyChangedSignal("Text"), function() applySearch(currentPage, lower(sbox.Text)) end)

local navItems = {}
local pageToken = 0
selectPage = function(id, instant)
	local page = Pages[id]
	Mobile.CloseDrawer()
	if not page or currentPage == page then return end
	Popup.close()
	local old = currentPage
	if old and sbox.Text ~= "" then applySearch(old, "") end
	currentPage = page
	prefs.page = id
	savePrefs()
	if sbox.Text ~= "" then sbox.Text = "" end
	if old then old.scroll.Visible = false end
	page.scroll.Visible = true
	pageToken += 1
	local my = pageToken
	if instant then
		page.scroll.Position = UDim2.fromOffset(0, 0)
	else
		page.scroll.Position = UDim2.fromOffset(0, 18)
		tw(page.scroll, 0.45, { Position = UDim2.fromOffset(0, 0) })
		cover.Visible = true
		cover.BackgroundTransparency = 0
		tw(cover, 0.32, { BackgroundTransparency = 1 })
		task.delay(dur(0.33) + 0.02, function() if pageToken == my then cover.Visible = false end end)
	end
	titleL.Text = page.title
	subL.Text = page.subtitle
	if not instant and not Mobile.compact then
		titleL.TextTransparency, subL.TextTransparency = 1, 1
		titleL.Position = UDim2.fromOffset(32, 13)
		tw(titleL, 0.4, { TextTransparency = 0, Position = UDim2.fromOffset(22, 13) })
		tw(subL, 0.55, { TextTransparency = 0 })
	end
	local item = navItems[id]
	if item then
		tw(indicator, instant and 0 or 0.42, { Position = UDim2.fromOffset(0, item.y) }, Enum.EasingStyle.Quint)
		if not instant then
			indBar.Size = UDim2.fromOffset(3, 6)
			tw(indBar, 0.5, { Size = UDim2.fromOffset(3, 18) }, Enum.EasingStyle.Back)
		end
	end
	for pid, it in pairs(navItems) do
		local sel = pid == id
		repaint(it.label, "TextColor3", sel and "text" or "sub", instant and 0 or 0.25)
		it.icon:setToken(sel and "accent" or "muted", instant and 0 or 0.25)
		it.label.Font = sel and FONT.bold or FONT.semi
	end
	if page.onShow then page.onShow() end
end
local function buildNav()
	local y = 0
	local lastGroup
	for _, page in ipairs(PageOrder) do
		if page.group ~= lastGroup then
			lastGroup = page.group
			text(nav, page.group, 10, FONT.bold, "muted", { Position = UDim2.fromOffset(12, y + (y > 0 and 8 or 2)), Size = UDim2.new(1, -12, 0, 14) })
			y += y > 0 and 28 or 20
		end
		local b = button(nav, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 34), ZIndex = 2 })
		local icon = Icon(b, page.icon, "muted", 16, { Position = UDim2.new(0, 13, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
		local label = text(b, page.title, 13, FONT.semi, "sub", { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -44, 1, 0) })
		local item = { button = b, icon = icon, label = label, y = y }
		navItems[page.id] = item
		on(b.MouseEnter, function()
			if currentPage ~= page then repaint(label, "TextColor3", "text", 0.15) end
			tw(label, 0.25, { Position = UDim2.fromOffset(44, 0) })
			tw(icon.frame, 0.25, { Position = UDim2.new(0, 15, 0.5, 0) })
		end)
		on(b.MouseLeave, function()
			if currentPage ~= page then repaint(label, "TextColor3", "sub", 0.2) end
			tw(label, 0.25, { Position = UDim2.fromOffset(40, 0) })
			tw(icon.frame, 0.25, { Position = UDim2.new(0, 13, 0.5, 0) })
		end)
		on(b.MouseButton1Click, function() selectPage(page.id) end)
		y += 36
	end
	nav.CanvasSize = UDim2.fromOffset(0, y + 4)
end

local function ms(c, id, label, min, max)
	return c:slider({ key = id, label = label, min = min, max = max, step = (max - min) > 600 and 10 or 5, mul = 1000, suffix = " мс" })
end
local function pct(c, id, label, min, max)
	return c:slider({ key = id, label = label, min = min or 0, max = max or 100, step = 1, suffix = "%" })
end
local function units(c, id, label, min, max)
	return c:slider({ key = id, label = label, min = min, max = max, step = 1, suffix = " ед." })
end
local function stamina(c, id, label, min, max)
	local p = pct(c, id, label, min, max)
	local r = c:slider({ key = id .. ".raw", label = label, min = 0, max = staminaMax, step = 1, suffix = " ед." })
	staminaControls[id] = r
	local deps = { "stamina.units" }
	local dodge = string.match(id, "^autoDodge%.") ~= nil
	if dodge then table.insert(deps, "autoDodge.staminaLimit") end
	p:showWhen(deps, function() return get("stamina.units") ~= "raw" and (not dodge or get("autoDodge.staminaLimit")) end)
	r:showWhen(deps, function() return get("stamina.units") == "raw" and (not dodge or get("autoDodge.staminaLimit")) end)
	return p
end
local function choose(c, id, label, vals, labels, width)
	return c:dropdown({ key = id, label = label, options = vals, width = width or 210, display = function(v) return labels[v] or tostring(v) end })
end
local UNIT_LABELS = { percent = "Проценты (%)", raw = "Единицы стамины" }

--------------------------------------------------------------------------------
-- Forbidden controls
 do
 local page=Page("movement","Stamina","Бесконечная стамина","motion","ИГРА")
 FeatureCard(page,"stamina")
 local _,a=FeatureCard(page,"dribble")
 a:slider({key="dribble.range",label="Радиус обнаружения угроз",min=5,max=50,step=1,suffix=" studs"})
 a:label("Реагирует на угрозу отбора при владении мячом. Игровая перезарядка и блокировки сохраняются.")
 end
 do
 local page=Page("goalkeeper","Goalkeeper","Автоматический вратарь и позиционирование","shield","ИГРА")
 local _,a=FeatureCard(page,"keeper")
 a:toggle({key="dribble.keeper",label="Автодрибл за вратаря",desc="Выключено: на роли вратаря автоматический дриблинг запрещён. Ручной дриблинг и полевой AutoDribble сохраняются."})
 a:slider({key="keeper.KeeperSaveReserveMs",label="Запас до пересечения ворот",min=0,max=200,step=1,suffix=" мс"})
 a:buttons({
  {text="0 мс",callback=function()if options.Action then options.Action("keeperReserveZero")end end},
  {text="45 мс",callback=function()if options.Action then options.Action("keeperReserve45")end end},
  {text="Сброс",callback=function()if options.Action then options.Action("resetKeeperReserve")end end},
 })
 a:label("Меньший запас разрешает более поздний контакт с мячом. Значение по умолчанию — 45 мс. Радиус ближнего отбора — 12 studs.")
 a:label("Для сейвов нужна активная роль вратаря.")
 choose(a,"keeper.KeeperDecisionMode","Условия Dive",{"Dynamic","GoalOnly","Close"},{Dynamic="Динамический",GoalOnly="Только защита створа",Close="Ближняя зона"})
 a:slider({key="keeper.KeeperDangerDepth",label="Глубина опасной зоны перед воротами",min=5,max=40,step=1,suffix=" studs"})
 a:label("Динамический: сейвы по траектории и отбор у владельца мяча. Защита створа: без отбора. Ближняя зона: действия только рядом или перед воротами. Любой Dive проверяет игровой контакт.")
 choose(a,"keeper.KeeperStyle","Стиль",{"Legit","Blatant"},{Legit="Legit",Blatant="Blatant"})
 a:label("Стиль не переключается сам. Blatant автоматически выбирает доступный сейв по полёту мяча; Legit сохраняет свою реакцию. При владении соперника используется отдельный ближний Dive.")
 a:slider({key="keeper.LegitReactionMs",label="Время реакции",min=0,max=500,step=10,suffix=" ms"})
 choose(a,"keeper.KeeperDiveFilter","Направления прыжка",{"Forward","Left","Right","Left + Right","All"},{Forward="Вперёд",Left="Влево",Right="Вправо",["Left + Right"]="Влево и вправо",All="Все"})
 a:toggle({key="keeper.KeeperManualFirst",label="Приоритет ручного управления"})
 a:toggle({key="keeper.KeeperFriendCheck",label="Учитывать друзей"})
 a:toggle({key="keeper.KeeperTryEveryShot",label="Дополнительный поиск сейва",desc="Только подтверждённый контакт до гола. Без перехвата Dive не выполняется."})
 a:toggle({key="keeper.KeeperHighBallJumps",label="Прыжки за высокими мячами"})
 a:toggle({key="keeper.KeeperJumpThenDive",label="Прыжок перед броском"})
 _,a=FeatureCard(page,"dive")
 a:label("Наведение ручного Dive: полёт мяча и доступность контакта.")
 a:toggle({key="dive.coverVolley",label="Навес: перекрывать подтверждённый подхват",desc="Проверяет реальную возможность Volley у соперников и перекрывает подхват или последующий удар."})
 a:slider({key="dive.fov",label="Угол наведения",min=30,max=360,step=10,suffix="°"})
 a:slider({key="dive.range",label="Дистанция захвата мяча",min=5,max=100,step=5,suffix=" studs"})
 local b=Section(page,"Позиционирование")
 b:toggle({key="keeper.KeeperAutoPosition",label="Автоматически занимать позицию",desc="Нейтральная позиция у центра с небольшим боковым смещением."})
 b:toggle({key="keeper.KeeperTrackBall",label="Следовать за полётом мяча",desc="Смещаться к стороне мяча при пасах, даже пока принимающий игрок не определён. Работает с автоматическим позиционированием; сам по себе не вызывает Dive."})
 b:toggle({key="keeper.KeeperFollowFreeBall",label="Перестраиваться при свободных пасах",desc="Только движение внутри ворот. Не включает Dive на пас мимо створа."})

 b:toggle({key="keeper.KeeperPreShotCoverage",label="Прикрывать ворота до удара"})
 b:toggle({key="keeper.KeeperBackRecovery",label="Возвращаться назад"})
 b:toggle({key="keeper.KeeperCloseRush",label="Автоотбор: Dive в соперника с мячом",desc="Ближний отбор при настоящем владении соперника и проверенном контакте. Отдельно от выхода шагом."})
 b:toggle({key="keeper.KeeperCarrierSilentAim",label="Silent Aim: Dive в владельца мяча",desc="Точное направление без поворота камеры. Срабатывает при входе в радиус, если контакт доступен и Dive готов."})
 b:slider({key="keeper.KeeperCloseRange",label="Радиус Dive в соперника с мячом",min=3,max=25,step=1,suffix=" studs"})
 b:slider({key='keeper.AutoTackleLead',label='Упреждение движения соперника',min=0,max=200,step=5,suffix='%'})
 b:label('Радиус по умолчанию — 12 studs. Упреждение 100% учитывает игровую задержку отображения; 0% берёт текущую позицию. Отбор направлен только на соперника, который владеет мячом. Стена, защищённый Dribble и недоступный контакт отменяют попытку.')

 b:toggle({key="keeper.KeeperRushOut",label="Выбегать из ворот"})
 end
-- Клавиши
--------------------------------------------------------------------------------
do
	local page = Page("binds", "Клавиши", "Нажми на клавишу, чтобы переназначить · Backspace — снять", "keyboard", "СИСТЕМА")
	local s = Section(page, "Горячие клавиши", "Esc — отмена, повтор клавиши снимает её с другой функции")
	for _, b in ipairs(BINDS) do s:keybind({ label = b.title, key = b.id }) end
end

--------------------------------------------------------------------------------
-- Темы
--------------------------------------------------------------------------------
do
	local page = Page("settings", "Настройки", "Интерфейс, HUD и сессия", "gear", "СИСТЕМА")
	local s = Section(page, "Интерфейс")
	s:keybind({ label = "Открыть / закрыть меню", key = "ui.menuKey" })
	s:slider({ key = "pref:scale", label = "Масштаб интерфейса", min = 0.6, max = 1.5, step = 0.05, suffix = "x" })
 s:sub("Телефон: размер меню")
 s:slider({key='pref:phoneScale',label='Масштаб на телефоне',min=.85,max=1.3,step=.05,suffix='x'})
 s:slider({key='pref:phoneWidth',label='Ширина меню на телефоне',min=65,max=100,step=5,mul=100,suffix='%'})
 s:slider({key='pref:phoneHeight',label='Высота меню на телефоне',min=55,max=100,step=5,mul=100,suffix='%'})
 s:label('На телефоне разделы открываются кнопкой «Меню». Все параметры доступны через прокрутку. Размер также меняется за нижний правый угол.')
	s:toggle({ key = "pref:blur", label = "Размытие фона при открытом меню" })
	s:toggle({ key = "pref:watermark", label = "Ватермарка", desc = "FPS, пинг и время в углу экрана" })
	s:toggle({ key = "pref:keybinds", label = "Окно биндов", desc = "Список функций и их клавиш поверх игры" })
	s:toggle({ key = "pref:mobileButton", label = "Плавающая кнопка меню", desc = "Удобно на телефоне и планшете" })
	s:button({ text = "Сбросить положение и размер окна", callback = function()
		prefs.phoneScale,prefs.phoneWidth,prefs.phoneHeight=1,.96,.94
        W, H = 780, 520
		prefs.winW, prefs.winH, prefs.winPos = W, H, false
		savePrefs()
		Mobile.Fit()
	end })
	local reset=Section(page,"Стандартные настройки","ПКМ по параметру — сбросить только его")
 reset:button({text="Reset all — сбросить всё",callback=function()API.ResetAll()end})
 local x = Section(page, "Сессия", "Forbidden " .. VERSION .. " · Forbidden")
	x:keybind({ label = "Выгрузить скрипт", key = "bind.unload" })
	x:button({ text = "Выгрузить скрипт", style = "danger", confirm = "Нажми ещё раз для выгрузки", callback = function()
		if options.Action then options.Action("unload") else API.Destroy() end
	end })
	watch("pref:scale", function(v)
		Mobile.Fit()
	end)
	watch("pref:blur", function() setBlur(Win.visible) end)
end

--------------------------------------------------------------------------------
-- Ватермарка
--------------------------------------------------------------------------------
local wm = frame(gui, { Name = "Watermark", Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.04, ZIndex = 5 })
if type(prefs.wmPos) == "table" and #prefs.wmPos == 4 then wm.Position = UDim2.new(prefs.wmPos[1], prefs.wmPos[2], prefs.wmPos[3], prefs.wmPos[4]) end
corner(wm, 10)
paint(wm, "BackgroundColor3", "card")
strokeOf(wm, "stroke")
addScaler(wm)
padding(wm, 8, 12, 0, 0)
hlist(wm, 8)
do
	local lb = frame(wm, { Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 0, BackgroundColor3 = WHITE, LayoutOrder = 1 })
	corner(lb, 6)
	accentGradient(lb, 45)
	text(lb, "V", 11, FONT.black, "onAccent", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	local nm = text(wm, "FORBIDDEN", 12, FONT.black, "white", { Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2 })
	accentGradient(nm, 0)
end
local wmText = text(wm, "", 12, FONT.semi, "sub", { Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3 })
draggable(wm, wm, function()
	local p = wm.Position
	prefs.wmPos = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }
	savePrefs()
end)
wm.Active = true
wm.Visible = prefs.watermark
watch("pref:watermark", function(v) wm.Visible = v end)

--------------------------------------------------------------------------------
-- Окно биндов
--------------------------------------------------------------------------------
local kb = frame(gui, { Name = "Keybinds", Position = UDim2.new(0, 16, 0.38, 0), Size = UDim2.fromOffset(214, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0.04, ZIndex = 6 })
if type(prefs.kbPos) == "table" and #prefs.kbPos == 4 then kb.Position = UDim2.new(prefs.kbPos[1], prefs.kbPos[2], prefs.kbPos[3], prefs.kbPos[4]) end
kb.Active = true
corner(kb, 12)
paint(kb, "BackgroundColor3", "card")
strokeOf(kb, "stroke")
addScaler(kb)
padding(kb, 12, 12, 10, 10)
vlist(kb, 4)
do
	local head = frame(kb, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 0 })
	Icon(head, "keyboard", "accent", 14, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) })
	text(head, "Бинды", 13, FONT.bold, "text", { Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -60, 1, 0) })
	local count = text(head, "", 11, FONT.bold, "accent", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(50, 22), TextXAlignment = Enum.TextXAlignment.Right })
	local line = frame(kb, { Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = WHITE, LayoutOrder = 1 })
	accentGradient(line, 0)
	local rows = {}
	local function recount()
		local on_, total = 0, 0
		for _, b in ipairs(BINDS) do
			if b.toggle then
				total += 1
				if get(b.toggle) then on_ += 1 end
			end
		end
		count.Text = on_ .. " / " .. total
	end
	for i, b in ipairs(BINDS) do
		if b.toggle then
			local row = frame(kb, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = i + 1 })
			local dot = frame(row, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 1, 0.5, 0), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 0 })
			corner(dot, true)
			paint(dot, "BackgroundColor3", "muted")
			local name = text(row, b.title, 12, FONT.semi, "muted", { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -64, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
			local key = text(row, "", 11, FONT.bold, "muted", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(50, 20), TextXAlignment = Enum.TextXAlignment.Right })
			local function render(instant)
				local v = get(b.toggle) and true or false
				local k = instant and 0 or 1
				repaint(dot, "BackgroundColor3", v and "accent" or "muted", 0.25 * k)
				repaint(name, "TextColor3", v and "text" or "muted", 0.25 * k)
				repaint(key, "TextColor3", v and "accent" or "muted", 0.25 * k)
				key.Text = "[" .. keyName(get(b.id)) .. "]"
				row.Visible = keyName(get(b.id)) ~= "—" or v
				if v and not instant then
					dot.Size = UDim2.fromOffset(12, 12)
					tw(dot, 0.4, { Size = UDim2.fromOffset(6, 6) }, Enum.EasingStyle.Back)
				end
				recount()
			end
			watch(b.toggle, function() render() end)
			watch(b.id, function() render(true) end)
			render(true)
			rows[#rows + 1] = row
		end
	end
end
draggable(kb, kb, function()
	local p = kb.Position
	prefs.kbPos = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }
	savePrefs()
end)
kb.Visible = prefs.keybinds
watch("pref:keybinds", function(v) kb.Visible = v end)

--------------------------------------------------------------------------------
-- Плавающая кнопка
--------------------------------------------------------------------------------
-- A persistent launcher lives outside the window holder: the X hides only
-- the window, so the launcher remains available on desktop and touch devices.
local mb = button(gui, { Name = "MenuButton", AnchorPoint = Vector2.new(0.5, 0.5),
 Position = UDim2.new(1, -46, 0.5, 0), Size = UDim2.fromOffset(48, 48),
 BackgroundTransparency = 0, BackgroundColor3 = WHITE, ZIndex = 7, Selectable = true })
local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge end
if type(prefs.mbPos)=='table'and #prefs.mbPos==4 then
 local valid=true
 for _,value in ipairs(prefs.mbPos)do if not finite(value)then valid=false;break end end
 if valid then mb.Position=UDim2.new(prefs.mbPos[1],prefs.mbPos[2],prefs.mbPos[3],prefs.mbPos[4])end
end
corner(mb, true)
accentGradient(mb, 45)
addScaler(mb)
text(mb, "F", 20, FONT.black, "onAccent", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
local mbStroke = new("UIStroke", { Thickness = 1, Transparency = 0.25, Parent = mb })
paint(mbStroke, "Color", "accent")
local function clampLauncher()
 if not alive then return end
 local camera=workspace.CurrentCamera
 local view=gui.AbsoluteSize
 if not view or view.X<=0 or view.Y<=0 then return end
 local size=mb.AbsoluteSize
 local halfX=(size.X>0 and size.X or 48*prefs.scale)*.5
 local halfY=(size.Y>0 and size.Y or 48*prefs.scale)*.5
 local marginX,marginY=math.min(halfX+8,view.X*.5),math.min(halfY+8,view.Y*.5)
 local p=mb.Position
 local x=math.clamp(p.X.Scale*view.X+p.X.Offset,marginX,view.X-marginX)
 local y=math.clamp(p.Y.Scale*view.Y+p.Y.Offset,marginY,view.Y-marginY)
 mb.Position=UDim2.fromOffset(x,y)
end
updateFloatingMenu=function()
 mb.Visible=alive and not Win.visible
 if mb.Visible then clampLauncher()end
end
draggable(mb, mb, function(moved)
 if not alive or Win.visible then return end
 clampLauncher()
 if moved then
  local p=mb.Position
  prefs.mbPos={p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset}
  savePrefs()
 else
  Win.show()
 end
end)
on(mb.MouseEnter,function()tw(mbStroke,.15,{Transparency=0})end)
on(mb.MouseLeave,function()tw(mbStroke,.15,{Transparency=.25})end)
on(mb:GetPropertyChangedSignal('AbsoluteSize'),clampLauncher)
local viewportConnection
local function bindLauncherCamera()
 if viewportConnection then viewportConnection:Disconnect();viewportConnection=nil end
 local camera=workspace.CurrentCamera
 if camera then viewportConnection=on(camera:GetPropertyChangedSignal('ViewportSize'),clampLauncher)end
 clampLauncher()
end
on(workspace:GetPropertyChangedSignal('CurrentCamera'),bindLauncherCamera)
bindLauncherCamera()
prefs.mobileButton=true
updateFloatingMenu()

--------------------------------------------------------------------------------
-- Ввод
--------------------------------------------------------------------------------
local bindPolicy=(function()
-- Input state is independent of the visual widgets; no repeated key toggles.
return function(c)
 local down,held,actionHeld={},{},{}
 local api={}
 local function abort(b)
  if c.Action and(b.action or b.abortAction)then c.Action(b.abortAction or'abortFakeShot')end
  actionHeld[b.id]=nil
  if b.toggle and(held[b.toggle]or b.abortToggle)then held[b.toggle]=nil;c.Set(b.toggle,false)end
 end
 function api.Press(name)
  if down[name]then return end
  down[name]=true
  for _,b in c.Binds do
   if c.Get(b.id)==name and b.command then
    if c.Action then c.Action(b.action)end
    return -- A selected mode command owns this key; do not toggle the master again.
   end
   if c.Get(b.id)==name and b.toggle then
    if b.once then
     if c.Get(b.toggle)and c.Action then c.Action(b.action)end
     continue
    end
    local mode=c.Get(b.mode)
    if mode=='Always'then continue end
    if b.action then
     actionHeld[b.id]=name
     local enabled=mode=='Hold'or not c.Get(b.toggle)
     if mode=='Hold'then held[b.toggle]=name end
     c.Set(b.toggle,enabled)
     if c.Action then
      if enabled then c.Action(b.action)
      elseif b.releaseAction then c.Action(b.releaseAction)end
     end
    elseif mode=='Hold'then held[b.toggle]=name;c.Set(b.toggle,true)
    else c.Set(b.toggle,not c.Get(b.toggle))end
   end
  end
 end
 function api.Release(name)
  down[name]=nil
  for _,b in c.Binds do
   if actionHeld[b.id]==name then
    actionHeld[b.id]=nil
    if c.Get(b.mode)=='Hold'then
     if b.releaseAction and c.Action then c.Action(b.releaseAction)end
     if b.toggle then held[b.toggle]=nil;c.Set(b.toggle,false)end
    end
   end
  end
  for toggle,key in held do if key==name then held[toggle]=nil;c.Set(toggle,false)end end
 end
 function api.ReleaseAll()
  if c.Action then
   c.Action('abortFakeShot')
   for _,b in c.Binds do if b.abortAction then abort(b)end end
  end
  table.clear(down);table.clear(actionHeld)
  for toggle in held do c.Set(toggle,false)end
  table.clear(held)
 end
 function api.ModeChanged(b,mode)
  abort(b)
  if b.once then return end
  if b.action and mode~='Hold'and mode~='Toggle'then c.Set(b.mode,b.defaultMode or'Hold');return end
  if b.toggle then
   if mode=='Hold'then c.Set(b.toggle,false)
   elseif mode=='Always'then c.Set(b.toggle,true)end
  end
 end
 function api.KeyChanged(b)abort(b)end
 for _,b in c.Binds do
  if b.toggle and b.mode and c.Get(b.mode)=='Always'then c.Set(b.toggle,true)end
 end
 return api
end

end)()({Binds=BINDS,Get=get,Set=set,Action=options.Action})
local function releaseHeld()bindPolicy.ReleaseAll()end
on(UIS.InputBegan,function(input,processed)
 if not alive then return end
 if Capture.active then Capture.handle(input);return end
 if UIS:GetFocusedTextBox()then return end
 local name=input.UserInputType==Enum.UserInputType.Keyboard and input.KeyCode.Name or input.UserInputType.Name
 if name==values['ui.menuKey']then Win.toggle();return end
 if not processed then bindPolicy.Press(name)end
end)
on(UIS.InputEnded,function(input)
 local name=input.UserInputType==Enum.UserInputType.Keyboard and input.KeyCode.Name or input.UserInputType.Name
 bindPolicy.Release(name)
end)
on(UIS.WindowFocusReleased,releaseHeld)
for _,b in BINDS do
 if b.toggle then
  watch(b.id,function()bindPolicy.KeyChanged(b)end)
  if b.mode then watch(b.mode,function(mode)bindPolicy.ModeChanged(b,mode)end)end
 end
end

--------------------------------------------------------------------------------
-- Кадровый цикл
--------------------------------------------------------------------------------
do
	local frames, acc, fps = 0, 0, 60
	local lastRain = 0
	local pulse = 0
	on(RunService.RenderStepped, function(dt)
		if not alive then return end
		frames += 1
		acc += dt
		if acc >= 0.5 then
			fps = math.floor(frames / acc + 0.5)
			frames, acc = 0, 0
			if wm.Visible then
				local ping = "—"
				local ok, v = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
				if ok and type(v) == "number" then ping = string.format("%d мс", v) end
				wmText.Text = string.format("·  %d fps  ·  %s  ·  %s", fps, ping, os.date("%H:%M"))
			end
		end
		local now = os.clock()
		if prefs.glow and Win.visible and not prefs.reduced then
			ringGrad.Rotation = (now * 50 * prefs.speed) % 360
		end
		if prefs.rainbow and now - lastRain > 1 / 30 then
			lastRain = now
			rainbowStep()
		end
		if not prefs.reduced then
			pulse = (math.sin(now * 2.2) + 1) / 2
			logoGlow.Thickness = 1 + pulse * 3
			logoGlow.Transparency = 0.35 + pulse * 0.5
			mbGlow.Thickness = 2 + pulse * 4
		end
	end)
end

--------------------------------------------------------------------------------
-- Запуск
--------------------------------------------------------------------------------
buildNav()
-- Scope the responsive window/drawer state so it installs no game hooks.
do
local compute=(function()
-- Logical window dimensions inside the actual ScreenGui safe rectangle.
return function(c)
 local function number(v,d,lo,hi)
  if type(v)~='number'or v~=v or math.abs(v)==math.huge then v=d end
  return math.clamp(v,lo,hi)
 end
 local width=math.max(1,c.width);local height=math.max(1,c.height)
 local compact=c.touch or width<760 or width/number(c.scale,1,.6,1.5)<720
 local scale=compact and number(c.phoneScale,1,.85,1.3)or number(c.scale,1,.6,1.5)
 local margin=math.min(12,width*.03,height*.03)
 local availableW=math.max(1,width-margin*2);local availableH=math.max(1,height-margin*2)
 local w,h
 if compact then
  w=availableW*number(c.phoneWidth,.96,.65,1)
  h=availableH*number(c.phoneHeight,.94,.55,1)
 else
  w=math.min(number(c.winW,740,660,1200)*scale,availableW)
  h=math.min(number(c.winH,540,420,860)*scale,availableH)
 end
 return{compact=compact,scale=scale,width=math.max(1,math.floor(w/scale)),height=math.max(1,math.floor(h/scale)),
  maxWidth=availableW/scale,maxHeight=availableH/scale,centerX=width*.5,centerY=height*.5,
  physicalWidth=math.floor(w/scale)*scale,physicalHeight=math.floor(h/scale)*scale}
end

end)()
local drawerOpen=false
local shade=button(body,{Name='NavigationDismiss',Size=UDim2.fromScale(1,1),BackgroundTransparency=.35,Visible=false,ZIndex=40})
paint(shade,'BackgroundColor3','bg')
local menu=button(top,{Name='PhoneSections',Text='Меню',Font=FONT.bold,TextSize=13,Size=UDim2.fromOffset(56,44),Position=UDim2.fromOffset(8,4),Visible=false,ZIndex=12,BackgroundTransparency=0})
corner(menu,8);paint(menu,'BackgroundColor3','elev');paint(menu,'TextColor3','text')
local drawerClose=button(side,{Name='CloseSections',AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-4,0,4),Size=UDim2.fromOffset(44,44),Visible=false,ZIndex=12})
Icon(drawerClose,'close','text',16,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5)})
local function drawer(value)
 drawerOpen=Mobile.compact and value==true
 shade.Visible=drawerOpen
 side.Visible=not Mobile.compact or drawerOpen
 drawerClose.Visible=drawerOpen
end
Mobile.CloseDrawer=function()drawer(false)end
on(menu.MouseButton1Click,function()drawer(not drawerOpen)end)
on(shade.MouseButton1Click,Mobile.CloseDrawer)
on(drawerClose.MouseButton1Click,Mobile.CloseDrawer)
local fitting=false
local gripPositions={}
for _,child in ipairs(grip:GetChildren())do if child:IsA('GuiObject')then gripPositions[child]=child.Position end end
function Mobile.Bounds()
 local size=gui.AbsoluteSize
 local width,height=size.X,size.Y
 if width<=0 or height<=0 then
  local camera=workspace.CurrentCamera;size=camera and camera.ViewportSize or Vector2.new(800,600)
  width,height=size.X,size.Y
 end
 local focused=UIS:GetFocusedTextBox()
 if UIS.TouchEnabled and focused and focused:IsDescendantOf(gui)then
  pcall(function()
   if UIS.OnScreenKeyboardVisible then
    local topY=UIS.OnScreenKeyboardPosition.Y-gui.AbsolutePosition.Y
    if topY>120 then height=math.min(height,topY-8)end
   end
  end)
 end
 return Vector2.new(width,height)
end
function Mobile.Fit()
 if fitting or not alive then return end;fitting=true
 local bounds=Mobile.Bounds()
 local layout=compute({width=bounds.X,height=bounds.Y,touch=UIS.TouchEnabled,scale=prefs.scale,
  phoneScale=prefs.phoneScale,phoneWidth=prefs.phoneWidth,phoneHeight=prefs.phoneHeight,winW=prefs.winW,winH=prefs.winH})
 Mobile.compact=layout.compact;Mobile.scale=layout.scale;Mobile.layout=layout
 W,H=layout.width,layout.height
 local phone=layout.compact
 local narrow=phone and W<400
 local short=phone and H<240
 TOP_H=phone and(short and 52 or(narrow and 132 or 104))or 54
 Win.scale.Scale=layout.scale
 holder.Size=UDim2.fromOffset(W,Win.minimized and TOP_H or H)
 if layout.compact then holder.Position=UDim2.fromOffset(layout.centerX,layout.centerY)
 else
  local p=holder.Position;local x=p.X.Scale*bounds.X+p.X.Offset;local y=p.Y.Scale*bounds.Y+p.Y.Offset
  holder.Position=UDim2.fromOffset(math.clamp(x,layout.physicalWidth*.5,bounds.X-layout.physicalWidth*.5),math.clamp(y,layout.physicalHeight*.5,bounds.Y-layout.physicalHeight*.5))
 end
 menu.Visible=phone
 side.Size=phone and UDim2.new(0,math.min(256,W-20),1,0)or UDim2.new(0,SIDE_W,1,0)
 side.ZIndex=phone and 50 or 1
 main.Position=UDim2.fromOffset(phone and 0 or SIDE_W,0)
 main.Size=UDim2.new(1,phone and 0 or -SIDE_W,1,0)
 top.Size=UDim2.new(1,0,0,TOP_H)
 topDivider.Position=UDim2.fromOffset(0,TOP_H)
 pageHost.Position=UDim2.fromOffset(0,TOP_H+1);pageHost.Size=UDim2.new(1,0,1,-TOP_H-1)
 titleL.Position=narrow and not short and UDim2.fromOffset(12,50)or UDim2.fromOffset(phone and 76 or 22,phone and 12 or 13)
 titleL.Size=UDim2.new(1,narrow and not short and -24 or(phone and -176 or -340),0,26)
 titleL.Visible=not(short and sbox:IsFocused())
 titleL.TextSize=phone and 16 or 19;subL.Visible=not phone
 search.AnchorPoint=phone and Vector2.zero or Vector2.new(1,.5)
 search.Visible=not short or sbox:IsFocused()
 search.Position=phone and(short and UDim2.fromOffset(68,4)or UDim2.fromOffset(12,narrow and 84 or 56))or UDim2.new(1,-88,.5,0)
 search.Size=phone and UDim2.new(1,short and -164 or -24,0,40)or UDim2.fromOffset(200,34)
 closeButton.Size=UDim2.fromOffset(phone and 44 or 30,phone and 44 or 30)
 minimizeButton.Size=closeButton.Size
 closeButton.Position=UDim2.new(1,phone and -4 or -14,0,phone and 26 or 27)
 minimizeButton.Position=UDim2.new(1,phone and -50 or -50,0,phone and 26 or 27)
 brand.Size=UDim2.new(1,phone and -112 or -60,0,22)
 brandSub.Size=UDim2.new(1,phone and -112 or -74,0,16)
 grip.Size=UDim2.fromOffset(phone and 44 or 16,phone and 44 or 16)
 for child,p in pairs(gripPositions)do child.Position=UDim2.new(p.X.Scale,p.X.Offset+(phone and 28 or 0),p.Y.Scale,p.Y.Offset+(phone and 28 or 0))end
 for _,scale in ipairs(scalers)do scale.Scale=layout.scale end
 drawer(drawerOpen)
 for _,update in ipairs(Mobile.rows)do update()end
 fitting=false
 local focused=UIS:GetFocusedTextBox()
 if phone and focused and currentPage and focused:IsDescendantOf(currentPage.scroll)then
  task.defer(function()
   if not alive or UIS:GetFocusedTextBox()~=focused then return end
   local scroll=currentPage.scroll
   local offset=focused.AbsolutePosition.Y-scroll.AbsolutePosition.Y
   if offset<8 or offset+focused.AbsoluteSize.Y>scroll.AbsoluteSize.Y-8 then
    scroll.CanvasPosition=Vector2.new(0,math.max(0,scroll.CanvasPosition.Y+offset-8))
   end
  end)
 end
end
function Mobile.Resized()
 local bounds=Mobile.Bounds()
 if Mobile.compact and Mobile.layout then
  local margin=math.min(12,bounds.X*.03,bounds.Y*.03)
  prefs.phoneWidth=math.clamp(W*Mobile.scale/math.max(1,bounds.X-2*margin),.65,1)
  prefs.phoneHeight=math.clamp(H*Mobile.scale/math.max(1,bounds.Y-2*margin),.55,1)
 else prefs.winW,prefs.winH=W,H end
 Mobile.Fit();savePrefs()
end
on(gui:GetPropertyChangedSignal('AbsoluteSize'),Mobile.Fit)
for _,property in {'OnScreenKeyboardVisible','OnScreenKeyboardPosition','OnScreenKeyboardSize'}do
 pcall(function()on(UIS:GetPropertyChangedSignal(property),Mobile.Fit)end)
end
for _,key in {'pref:scale','pref:phoneScale','pref:phoneWidth','pref:phoneHeight'}do watch(key,Mobile.Fit)end
on(holder:GetPropertyChangedSignal('AbsoluteSize'),function()
 if fitting then return end
 for _,update in ipairs(Mobile.rows)do update()end
end)
Mobile.Fit()
end

selectPage(Pages[prefs.page] and prefs.page or "goalkeeper", true)

local function playSplash(done)
	if prefs.reduced or not prefs.splash then done() return end
	local sp = new("CanvasGroup", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(280, 150), BackgroundTransparency = 1, ZIndex = 80, GroupTransparency = 0 })
	addScaler(sp)
	local lg = frame(sp, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 0, BackgroundColor3 = WHITE, Rotation = -90 })
	corner(lg, 18)
	accentGradient(lg, 45)
	local lgs = new("UIScale", { Scale = 0, Parent = lg })
	text(lg, "V", 30, FONT.black, "onAccent", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	local nm = text(sp, "FORBIDDEN", 26, FONT.black, "white", { Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1 })
	accentGradient(nm, 0)
	local trk = frame(sp, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 118), Size = UDim2.fromOffset(170, 4), BackgroundTransparency = 0 })
	corner(trk, true)
	paint(trk, "BackgroundColor3", "track")
	local fl = frame(trk, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
	corner(fl, true)
	accentGradient(fl, 0)
	local cap = text(sp, "Загрузка Forbidden…", 11, FONT.semi, "muted", { Position = UDim2.fromOffset(0, 128), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1 })
	tw(lgs, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
	tw(lg, 0.7, { Rotation = 0 }, Enum.EasingStyle.Back)
	task.delay(dur(0.2), function()
		tw(nm, 0.5, { TextTransparency = 0 })
		tw(cap, 0.5, { TextTransparency = 0 })
		tw(fl, 0.9, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Quad)
	end)
	task.delay(dur(1.3), function()
		tw(sp, 0.35, { GroupTransparency = 1 })
		tw(lgs, 0.35, { Scale = 1.3 })
		task.delay(dur(0.36), function()
			sp:Destroy()
			done()
		end)
	end)
end
playSplash(function()
	if not alive then return end
	Win.show()
	toast("Forbidden загружен", "success", "Меню: " .. keyName(values["ui.menuKey"]) .. " · " .. #Themes .. " тем в разделе «Темы»", 4.5)
end)

--------------------------------------------------------------------------------
-- HUD боя
--------------------------------------------------------------------------------
function API.CreateHUD()
	for _, p in ipairs({ parentGui, LP:FindFirstChild("PlayerGui") }) do
		if p then
			local old = p:FindFirstChild(HUD_NAME)
			if old then old:Destroy() end
		end
	end
	local hg = new("ScreenGui", { Name = HUD_NAME, ResetOnSpawn = false, DisplayOrder = 110, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	pcall(function() if syn and syn.protect_gui then syn.protect_gui(hg) end end)
	hg.Parent = parentGui
	local panel = frame(hg, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -24), Size = UDim2.fromOffset(300, 142), BackgroundTransparency = 0.05 })
	corner(panel, 14)
	paint(panel, "BackgroundColor3", "card")
	local hs = new("UIStroke", { Thickness = 1.5, Transparency = 0.35, Color = WHITE, Parent = panel })
	accentGradient(hs, 30)
	addScaler(panel)
	local pdot = frame(panel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20, 21), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
	corner(pdot, true)
	accentGradient(pdot, 0)
	local pring = frame(panel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20, 21), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 0.4 })
	corner(pring, true)
	paint(pring, "BackgroundColor3", "accent")
	if not prefs.reduced then
		TweenService:Create(pring, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1), { Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1 }):Play()
	end
	local state = text(panel, "В бою", 13, FONT.bold, "text", { Position = UDim2.fromOffset(34, 11), Size = UDim2.new(1, -120, 0, 20) })
	local tag = text(panel, "FORBIDDEN", 10, FONT.black, "white", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 14), Size = UDim2.fromOffset(80, 14), TextXAlignment = Enum.TextXAlignment.Right })
	accentGradient(tag, 0)
	local staminaText = text(panel, "Стамина", 12, FONT.semi, "sub", { Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -32, 0, 16) })
	local function bar(y, kind)
		local track = frame(panel, { Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 7), BackgroundTransparency = 0, ClipsDescendants = true })
		corner(track, true)
		paint(track, "BackgroundColor3", "track")
		local fill = frame(track, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
		corner(fill, true)
		accentGradient(fill, 0, kind)
		local proxy = frame(panel, { Visible = false, Size = UDim2.fromScale(1, 1) })
		proxy:GetPropertyChangedSignal("Size"):Connect(function()
			tw(fill, 0.28, { Size = proxy.Size })
		end)
		return proxy
	end
	local staminaBar = bar(58, "good")
	local guardText = text(panel, "Блок", 12, FONT.semi, "sub", { Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 16) })
	local guardBar = bar(92, "accent")
	local statsT = text(panel, "", 11, FONT.reg, "muted", { Position = UDim2.fromOffset(16, 110), Size = UDim2.new(1, -32, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	return { gui = hg, panel = panel, state = state, staminaText = staminaText, guardText = guardText, stamina = staminaBar, guard = guardBar, stats = statsT }
end

--------------------------------------------------------------------------------
-- Публичный API (совместим со старым адаптером)
--------------------------------------------------------------------------------
function API.set(key, value)
	if type(key) == "string" and values[key] ~= nil then set(key, value, true) end
end
function API.get(key) return values[key] end
function API.Show() Win.show() end
function API.Hide() Win.hide() end
function API.Toggle() Win.toggle() end
function API.IsVisible() return Win.visible end
function API.IsCapturing() return Capture.active ~= nil or UIS:GetFocusedTextBox() ~= nil end
function API.SetSettings(self, vals)
	if self ~= API then vals = self end
	for id, v in pairs(vals or {}) do
		if type(id) == "string" then
			if values[id] ~= v then
				values[id] = v
				emit(id, v)
			end
		end
	end
end
function API.GetSettings()
	local out = {}
	for k, v in pairs(values) do out[k] = v end
	return out
end
function API.SetFeatureStatus(self, id, txt, tone)
	if self ~= API then id, txt, tone = self, id, txt end
	local prev = statuses[id]
	txt = tostring(txt or "")
	if prev and prev.text == txt and prev.tone == tone then return end
	statuses[id] = { text = txt, tone = tone }
	for _, fn in ipairs(statusListeners[id] or {}) do pcall(fn, txt, tone) end
end
function API.OpenFeature(self, id, v)
	if self ~= API then id, v = self, id end
	local c = Cards[id]
	if c then c:setOpen(v) end
end
function API.SetStaminaMaximum(self, maximum)
	if self ~= API then maximum = self end
	maximum = type(maximum) == "number" and math.max(1, maximum) or 280
	if maximum == staminaMax then return end
	staminaMax = maximum
	for _, c in pairs(staminaControls) do c:SetRange(0, maximum) end
end
function API.UpdateServerList(self, ids, labels, status)
	if self ~= API then ids, labels, status = self, ids, labels end
	serverLabels = type(labels) == "table" and labels or {}
	if serverControl then serverControl:SetOptions(ids or { "none" }) end
	if status then toast("Серверы", "info", tostring(status)) end
end
function API.GetFeatures() return Cards end
function API.GetSkinControls() return skinControls end
function API.AddLog(level, msg)
	toast(tostring(msg), level == "error" and "error" or (level == "warn" and "warning") or (level == "success" and "success") or "info")
end
function API.Notify(self, msg, kind, body)
	if self ~= API then msg, kind, body = self, msg, kind end
	toast(tostring(msg), kind, body)
end
API.Components.Toast = toast
API.Components.SelectPage = function(id) selectPage(id) end
API.Components.ApplyTheme = function(name)
	prefs.theme = name
	prefs.customAccent=false;prefs.rainbow=false;emit("pref:customAccent",false);emit("pref:rainbow",false)
	savePrefs()
	applyTheme(true)
end
local function applyConfig(data)
 if not alive or type(data)~='table'then return 0 end
 local src=type(data.settings)=='table'and data.settings or data
 local staged=table.clone(values)
 local supplied,priorities,count={},{},0
 for id,value in pairs(src)do
  if type(id)=='string'then
   local key=id:gsub('^game%.','')
   if key=='keys.toggle'then key='ui.menuKey'end
   if type(value)=='table'and type(value.key)=='string'then value=value.key end
   if values[key]~=nil and type(values[key])==type(value)
    and(type(value)~='number'or value==value and math.abs(value)<math.huge)then
    local priority=id==key and 4 or id=='game.'..key and 3 or id=='keys.toggle'and 2 or 1
    if priority>(priorities[key]or 0)then
     if not supplied[key]then count+=1 end
     staged[key]=value;supplied[key]=true;priorities[key]=priority
    end
   end
  end
 end
 if count==0 then return 0 end
 -- Stop held actions before changing their bindings or configuration. A config
 -- load is not a physical key release and must not request a G finishing shot.
 if API.ReleaseHeld then API.ReleaseHeld()end
 if supplied['keeper.AutoGoalkeeper']and not supplied['keeper.enabled']then
  staged['keeper.enabled']=staged['keeper.AutoGoalkeeper']
 end
 local ranks={}
 if staged['rebound.enabled']~=nil then staged['rebound.enabled']=false end
 for _,bind in ipairs(BINDS)do
  if bind.mode and bind.toggle then
   local mode=staged[bind.mode]
   if mode~='Hold'and mode~='Always'and mode~='Toggle'then mode=bind.defaultMode or'Toggle'end
   if bind.action and mode=='Always'then mode=bind.defaultMode or'Hold'end
   staged[bind.mode]=mode;ranks[bind.mode]=2;ranks[bind.toggle]=4
   if mode=='Hold'then staged[bind.toggle]=false
   elseif mode=='Always'then staged[bind.toggle]=true end
  end
 end
 -- These legacy fields mirror the master setting, never override it merely
 -- because pairs() happened to visit a legacy key after the master key.
 if type(staged['keeper.enabled'])=='boolean'and staged['keeper.AutoGoalkeeper']~=nil then
  staged['keeper.AutoGoalkeeper']=staged['keeper.enabled']
 end
 if type(staged['pass.enabled'])=='boolean'and staged['pass.volley']~=nil then
  staged['pass.volley']=staged['pass.enabled']
 end
 if supplied['pass.curve']and not supplied['pass.trajectory']and staged['pass.trajectory']~=nil then
  staged['pass.trajectory']=staged['pass.curve']and'Curved'or'Straight'
 end
 if staged['pass.curve']~=nil and(staged['pass.trajectory']=='Auto'or staged['pass.trajectory']=='Curved'or staged['pass.trajectory']=='Straight')then
  staged['pass.curve']=staged['pass.trajectory']~='Straight'
 end
 local keys={}
 for key,value in pairs(staged)do
  if values[key]~=nil and type(values[key])==type(value)then keys[#keys+1]=key end
 end
 table.sort(keys,function(a,b)
  local first,second=ranks[a]or 1,ranks[b]or 1
  return first<second or first==second and a<b
 end)
 for _,key in ipairs(keys)do set(key,staged[key])end
 return count
end

API.ResetSetting=resetSetting
API.ApplyConfig=function(self,data)if self~=API then data=self end;return applyConfig(data)end
API.ResetAll=function()
 applyConfig({settings=options.Defaults or{}})
 if options.Save then options.Save()end
 toast('Все игровые настройки и бинды сброшены','success','Клавиша меню: '..keyName(values['ui.menuKey']))
end
API.Themes = Themes
API.TestBindInput=function(name,pressed)if pressed then return bindPolicy.Press(name)else return bindPolicy.Release(name)end end
API.ReleaseHeld=releaseHeld
API.GetTheme=function()return {name=prefs.theme,customAccent=prefs.customAccent,rainbow=prefs.rainbow,palette=P}end
API.Flush=function()return options.Save and options.Save()end
API.Root=gui
API.AuditTheme=function()local checked,bad=0,{};for inst,m in pairs(painted)do if inst.Parent then for prop,token in pairs(m)do checked+=1;if math.abs(inst[prop].R-P[token].R)+math.abs(inst[prop].G-P[token].G)+math.abs(inst[prop].B-P[token].B)>.002 then table.insert(bad,inst.Name..":"..prop..":"..token)end end end end;local gradientsChecked=0;for g,kind in pairs(gradients)do if g.Parent then gradientsChecked+=1;if tostring(g.Color)~=tostring(gradientColors(kind))then table.insert(bad,"gradient:"..g.Parent.Name)end end end;return {checked=checked,gradients=gradientsChecked,mismatches=bad}end
function API.Destroy()
	if not alive then return end
 releaseHeld()
	alive = false
	updateFloatingMenu()
	pcall(function() if options.Save then options.Save() end end)
	FS.writeJSON(PREF_PATH, prefs)
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	if blur then pcall(function() blur:Destroy() end) end
	Popup.close()
	local g = gui
	pcall(function()
		TweenService:Create(Win.scale, TweenInfo.new(0.2), { Scale = Mobile.scale * 0.9 }):Play()
		TweenService:Create(body, TweenInfo.new(0.2), { GroupTransparency = 1 }):Play()
	end)
	task.delay(0.22, function() pcall(function() g:Destroy() end) end)
	if shared.Forbidden == API then shared.Forbidden = nil end
end

shared.Forbidden = API
return API
end

local env=getgenv()
local keeper=assert(env.KaliRecoveredKeeper,'Viki: keeper missing')
local dribble=assert(env.KaliRecoveredAutoDribble,'Viki: dribble missing')
local stamina=assert(env.KaliRecoveredStamina,'Viki: stamina missing')
local dive=assert(env.ForbiddenDiveAim,'Viki: Dive Aimbot missing')
local settingsPath='ForbiddenVikiR102/settings.json'
local values={['dribble.enabled']=true,['dribble.keeper']=true,['dribble.range']=28,['bind.dribble']='',['bindmode.dribble']='Toggle',['keeper.enabled']=true,['stamina.enabled']=true,['dive.enabled']=true,
 ['dive.coverVolley']=false,['dive.fov']=180,['dive.range']=65,
 ['bind.keeper']='',['bind.dive']='',['bind.stamina']='',
 ['bindmode.keeper']='Toggle',['bindmode.dive']='Toggle',['bindmode.stamina']='Toggle',
 ['ui.menuKey']='Insert',['bind.unload']=''}
for key,value in keeper.Settings do values['keeper.'..key]=value end
values['keeper.enabled']=keeper.Settings.AutoGoalkeeper
-- Historical defaults and saved switches remain authoritative.
local defaults=table.clone(values)
local persisted=vikiPreviousSettings
if type(readfile)=='function'and type(isfile)=='function'and isfile(settingsPath)then
 local ok,result=pcall(function()return game:GetService('HttpService'):JSONDecode(readfile(settingsPath))end)
 if ok and type(result)=='table'then persisted=result.settings or result end
end
local function filtered(snapshot)
 local result={}
 for key,value in snapshot or{}do
  if values[key]~=nil and type(values[key])==type(value)then result[key]=value end
 end
 return normalizeInterfaceSettings(result,true)
end
for key,value in filtered(persisted)do values[key]=value end
local ui
local function save()
 if type(writefile)~='function'then return end
 pcall(function()
  if type(makefolder)=='function'then pcall(makefolder,'ForbiddenVikiR102')end
  writefile(settingsPath,game:GetService('HttpService'):JSONEncode({version=1,settings=values}))
 end)
end
local function changed(key,value)
 if values[key]==nil or type(values[key])~=type(value)then return end
 values[key]=value
 if key=='keeper.enabled'or key=='keeper.AutoGoalkeeper'then
  values['keeper.enabled']=value;values['keeper.AutoGoalkeeper']=value;keeper.SetEnabled(value)
 elseif key=='dribble.enabled'then dribble.SetEnabled(value)
 elseif key=='dribble.keeper'then dribble.SetGoalkeeperEnabled(value)
 elseif key=='dribble.range'then dribble.Settings.ScanRange=math.clamp(value,5,50)
 elseif key=='stamina.enabled'then stamina.SetEnabled(value)
 elseif key=='dive.enabled'then dive.SetEnabled(value)
 elseif key=='dive.coverVolley'then dive.Settings.CoverVolley=value
 elseif key=='dive.fov'then dive.Settings.DiveAimFov=math.clamp(value,30,360)
 elseif key=='dive.range'then dive.Settings.Range=math.clamp(value,5,100)
 elseif key:sub(1,7)=='keeper.'then
  local field=key:sub(8)
  if type(keeper.Settings[field])==type(value)then
   if field=='KeeperDecisionMode'and value~='Dynamic'and value~='GoalOnly'and value~='Close'then return end
   if field=='KeeperDangerDepth'then value=math.clamp(value,5,40)end
   if field=='KeeperSaveReserveMs'then value=math.clamp(value,0,200)end
   if field=='KeeperCloseRange'then value=math.clamp(value,3,25)end
   keeper.Settings[field]=value;values[key]=value;keeper.Controller.Refresh()
  end
 end
end
local function restore(snapshot)
 for key,value in filtered(snapshot)do changed(key,value)end
 if ui then ui:SetSettings(values)end
 save()
end
restore(values)
local unloaded=false
local destroyInterface
local function unload()
 if unloaded then return end;unloaded=true
 save()
 if destroyInterface then destroyInterface()end
 dive.Destroy();keeper.Destroy();stamina.Destroy();dribble.Destroy()
 if env.ForbiddenUI==ui then env.ForbiddenUI=nil end
 if env.KaliVesperUI==ui then env.KaliVesperUI=nil end
 env.ForbiddenViki=nil
 local family=env.ForbiddenKeeperFamily
 if family and family.Active and family.Active.UI==ui then
  family.Closed=true
  if env.ForbiddenKeeperFamily==family then env.ForbiddenKeeperFamily=nil end
 end
end
ui=createModernInterface({Load=function()return{settings=values}end,Defaults=defaults,
 OnChanged=changed,Save=save,
 Action=function(name)
  if name=='unload'then unload()
  elseif name=='keeperReserveZero'or name=='keeperReserve45'or name=='resetKeeperReserve'then
   changed('keeper.KeeperSaveReserveMs',name=='keeperReserveZero'and 0 or 45);ui:SetSettings(values);save()
  end
 end})
env.ForbiddenUI=ui;env.KaliVesperUI=ui
function ui.RestoreSettings(snapshot)restore(snapshot)end
function ui.ApplySetting(key,value)changed(key,value);ui:SetSettings(values);save()end
env.ForbiddenViki={Version='2026-12-04-viki-r102-test',UI=ui,Keeper=keeper,Dive=dive,Stamina=stamina,Dribble=dribble,Destroy=unload}
local originalDestroy=ui.Destroy
destroyInterface=function()
 if env.ForbiddenUI==ui then env.ForbiddenUI=nil end
 if env.KaliVesperUI==ui then env.KaliVesperUI=nil end
 return originalDestroy()
end
function ui.Destroy()unload()end
task.spawn(function()
 while not unloaded and env.ForbiddenViki and env.ForbiddenViki.UI==ui do
  local status=keeper.Status()
  ui:SetFeatureStatus('keeper',status.isKeeper and(status.enabled and'Вратарь активен'or'Выключено')or'Нужна роль вратаря')
  ui:SetFeatureStatus('dive',dive.Settings.DiveAimbot and'Наведение подключено'or'Выключено')
  ui:SetFeatureStatus('dribble',dribble.Status().enabled and'Включено'or'Выключено')
  ui:SetFeatureStatus('stamina',stamina.Status().enabled and'Включено'or'Выключено')
  task.wait(.4)
 end
end)
save()
print('FORBIDDEN_VIKI_R97_TEST_READY; Insert menu')
return env.ForbiddenViki

end,
})
