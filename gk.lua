-- Forbidden Viki R19 FIX 0ms — historical goalkeeper + stamina.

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
 local saved=env.ForbiddenUI and env.ForbiddenUI.GetSettings and env.ForbiddenUI:GetSettings()
 if type(readfile)=='function'and type(isfile)=='function'and isfile('ForbiddenVikiCollectionR19FIX/settings.json')then
  local ok,data=pcall(function()return game:GetService('HttpService'):JSONDecode(readfile('ForbiddenVikiCollectionR19FIX/settings.json'))end)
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
return startFamily({Env=env,Variant='R19FIX',Profile='ForbiddenVikiCollectionR19FIX',Preflight=preflight,Snapshot=snapshot,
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
local source='ForbiddenViki.Collection.R19FIX.InfiniteStamina'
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

if not getgenv().KaliRecoveredKeeper or getgenv().KaliRecoveredKeeper.Version~='2026-11-30-r19-repeat-zero-catch-recovery' then
(function()
-- Preserved goalkeeper code + new live bindings. Other hub features are not included.
local createKeeper=(function()
-- Complete native goalkeeper factory extracted from the preserved build.
-- Context is supplied by the caller; real-game behavior remains unverified.
local factory=function(f,a,a)return function(a,K,K)return function()local K=game:GetService("UserInputService");local S;if cloneref then K=cloneref(K);S=K;else S=K;end;local K,_={Dive="Modules.Actions.GoalkeeperDive",Dash="Modules.Actions.ActionMotion",Assist="Modules.Actions.GoalkeeperDiveAssist",Actions="Modules.Actions.ActionCommands",Protocol="Modules.Actions.ActionRemoteProtocol",Locks="Modules.Actions.ActionLocks",Contacts="Modules.Actions.GoalkeeperActions",Physics="Modules.Ball.Physics",Hitboxes="Modules.Gameplay.HitboxSettings",Prediction="Modules.Gameplay.GoalkeeperPrediction",Match="Modules.Gameplay.MatchSettings",Controllers="Modules.Characters.CharacterControllers",Grounding="Modules.Characters.Grounding",Ragdoll="Modules.Characters.Ragdoll",Renderer="Client.Gameplay.Ball.Renderer",Teams="Client.Gameplay.ActorTeams",Practice="Client.Gameplay.PracticeSession",Movement="Client.Gameplay.Player.Movement",Presentation="Client.Gameplay.Actions.GoalkeeperDivePresentation",Slide="Client.Gameplay.Actions.SlideTackleInput",Dodge="Client.Gameplay.Actions.Dodge",Freeze="Client.Gameplay.KickoffFreeze",Replay="Client.Gameplay.Replay.GoalReplay",Clock="Client.Player.CharacterMotionSmoothing",Keybinds="Modules.Gameplay.Keybinds",Role="Client.Gameplay.Player.GoalkeeperRole",Actors="Modules.Characters.Actors",Motion="Modules.Characters.CharacterMotion",Combat="Modules.Characters.CombatHitboxes",Dribble="Modules.Actions.Dodge",Flick="Modules.Actions.RainbowFlick",VolleyLock="Modules.Ball.VolleyLockOn"},{};f:te(_,0,Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,Enum.KeyCode.Up,Enum.KeyCode.Down,Enum.KeyCode.Left,Enum.KeyCode.Right);local Y,d,v,x,s,R,c,m,J,E,Q={"Dive","Tackle","Dribble","Jump","RainbowFlick"},{"F","L","R","LF","RF"},{"F","L","R","LF","RF","B","LB","RB"},{Forward={"F"},Left={"L","LF"},Right={"R","RF"},["Left + Right"]={"L","R","LF","RF"}},{"F","LF","L","LB","RF","R","RB","B"},{0.05,0.1,0.2,0.3},{0.1,0.18,0.26},{0.05,0.1,0.15,0.2,0.25,0.3,0.4,0.5,0.6,0.7},{CoverageRange=65,CoverageMinimumDepth=3,CoverageLeadSeconds=0.1,CoverageMaximumLead=2,CoverageStartRadius=0.9,CoverageStopRadius=0.45,CoverageUpdateHz=20,UrgentShotSeconds=0.55,PlannerHz=12,CloseShotPlannerHz=30,SampleStep=0.01,PredictionHorizon=1.6,DetectionRange=100,GoalMarginSeconds=0.045,JumpQueueEstimate=0.05,JumpQueueTimeout=0.45,JumpDiveMinimumAge=0.07,JumpRetrySeconds=0.65,HomeDepth=8,HomeRadius=2.5,PositionDeadzone=0.65,SafeLateralReach=14,PositionResponseSeconds=0.14,PositionStartDeadzone=1.15,HomeStopRadius=1.25,TargetChangeDeadzone=0.2,TargetResponseSeconds=0.16,ManualReleaseGrace=0.18,CachedFrameMaxAge=0.12,MaxFinalCandidates=6,PlannerCostRatio=2,RuntimeErrorRetrySeconds=0.25,RuntimeErrorLimit=3,WaitForecastSeconds=0.35,WaitLaunchReserveSeconds=0.1,WaitContactOrderMarginSeconds=0.035,WaitMinimumSeconds=0.015,WaitUrgentGoalSeconds=0.25,LateCommitSeconds=0.35,LockContactMarginSeconds=0.15,CatchWindowSeconds=0.15,FlickContactLimit=0.18,InterceptMinimumClearance=0.1,TryDiveSeconds=0.4,MissMinimumSpeed=25,MissFrontStuds=3,LegitCommitSeconds=0.14,LegitCommitSpread=0.06,LegitReachSlack=2,LegitTravelMargin=0.055,LegitBounceGap=0.15,LegitReadSeconds=0.12,LegitReadFreshSeconds=0.3,LegitReadFloor=0,LegitReadFloorSpread=0.025,LegitBlindFloor=0.06,LegitBlindFloorSpread=0.05,LegitFloorSlider=0.22,LegitJumpLead=0.2,AssistReachLimit=9,RushRange=12,RushGoalDepth=28,RushStep=0.02,RushContactLimit=0.35,RushOutDepth=36,RushOutGap=7,RushOutLane=4,RushOutRetreat=6,RushOutZoneMargin=3,ClaimRange=17,ClaimSettleSeconds=0.5,ClaimDrift=7,ClaimHoldSeconds=0.3,ClaimSideReach=4,ClaimYawReach=0.25},{},{nextActionAt=0,nextJumpAt=0,nextPlanAt=0,coverageNextAt=0,manualActionUntil=0,manualUntil=0};Q.queueEstimate=J.JumpQueueEstimate;Q.failures=0;Q.retryAt=0;Q.leaseId=0;Q.focused=true;Q.stick=Vector2.zero;Q.touches={};local G,U=setmetatable,{__mode="k"};Q.goalBasis=G({},U);Q.connections={};local G,N={},{};N.CFrame=CFrame.identity;local g=RaycastParams.new();local z=RaycastParams.new();U={g,z};for j,j in U,nil,nil do j.FilterType=Enum.RaycastFilterType.Exclude;j.RespectCanCollide=true;end;local function U(j)return Vector3.new(j.X,0,j.Z);end;local function j(W)return type(W)=="number"and W==W and math.abs(W)<math.huge;end;local function W(p)return typeof(p)=="Vector3"and j(p.X)and j(p.Y)and j(p.Z);end;local function p(H,y)H=U(H);return H.Magnitude>1.0E-4 and H.Unit or(y or Vector3.new(0,0,-1));end;local function H()if not(Q.focused)then return false;end;if S:GetFocusedTextBox()then return true;end;for y,y in _,nil,nil do if S:IsKeyDown(y)then return true;end;end;return Q.stick.Magnitude>0.12 or next(Q.touches)~=nil;end;local function _()local y=E.Keybinds.Get("Jump");for o,i in y.KeyCodes or{},nil,nil do for X,X in E.Keybinds.GetLinkedKeyCodes(i)do if E.Keybinds.IsGamepadKeyCode(X)then o=Enum.UserInputType.Gamepad1;if S:IsGamepadButtonDown(o,X)then return true;end;elseif S:IsKeyDown(X)then return true;end;end;end;for o,o in y.InputTypes or{},nil,nil do if o==Enum.UserInputType.MouseButton1 or o==Enum.UserInputType.MouseButton2 or o==Enum.UserInputType.MouseButton3 then if S:IsMouseButtonPressed(o)then return true;end;end;end;return false;end;local function y()if not(Q.focused)then return false;end;local o,i=pcall(_);return if o then i==true else not o;end;local function _()Q.positionActive=false;Q.positionTarget=nil;Q.positionGoal=nil;end;local function o(i)local X,q=Q.moveCharacter,Q.ownedMove;_();local T=false;if q then if q.Magnitude>0 then if X then if X.Parent then if i then if H()and not S:GetFocusedTextBox()then else local i=E.Controllers.GetMoveCommand(X);if i.Magnitude>0 then if i.Unit:Dot(q.Unit)>0.999 then E.Controllers.SetMoveCommand(X,Vector3.zero);T=true;else end;else end;end;else end;else end;else end;else end;else end;Q.ownedMove=nil;Q.moveCharacter=nil;a[1].keeperWalking=nil;return T;end;local function i(X)Q.lastFrame=nil;Q.keeperWait=nil;Q.coverageFrame=nil;Q.centreFrame=nil;Q.passCoverFrame=nil;Q.passCoverKey=nil;Q.passCoverNextAt=0;Q.ballCoverFrame=nil;Q.allowPositioning=false;Q.coverageNextAt=0;Q.nextPlanAt=0;o(X);end;local function X()
local roleDive=E.Role.Dive;
if Q.diveClockSource~=roleDive then
 Q.diveClockSource=roleDive;Q.diveClockFn=nil;Q.diveClockIndex=nil;Q.diveClockRetryAt=0;
end;
local q,T=Q.diveClockFn,Q.diveClockIndex;
if q then else
 local now=os.clock();
 if now<(Q.diveClockRetryAt or 0)then return nil;end;
 Q.diveClockRetryAt=now+1;
 Q.diveClockSearches=(Q.diveClockSearches or 0)+1;
if getupvalue then if not(getupvalues)then return nil;end;else return nil;end;for I,I in getupvalues(E.Role.Dive)do if type(I)=="function"then if debug.info(I,"n")=="performDive"then q=I;break;end;end;end;if not(q)then return nil;end;for I=1,40,1 do local B,O=pcall(getupvalue,q,I);if not(B)then break;end;if O==E.Dive then local B,O=pcall(getupvalue,q,I+1);T=if B then if type(O)=="number"then I+1 else T else T;break;end;end;if not(T)then return nil;end;Q.diveClockFn=q;Q.diveClockIndex=T;end;local I,B=pcall(getupvalue,q,T);return I and type(B)=="number"and B or nil;end;local function q(T)if X()then if setupvalue then pcall(setupvalue,Q.diveClockFn,Q.diveClockIndex,T);end;end;end;local createOwnedRecovery=(function()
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

end)();
local ownedRecovery=createOwnedRecovery({Clock=os.clock,
 Movement={ClearMultiplier=function(name)return E.Movement.ClearMultiplier(name);end,
  UnlockMovement=function(name)return E.Movement.UnlockMovement(name);end,
  SetJumpStateBlocked=function(name,value)return E.Movement.SetJumpStateBlocked(name,value);end},
 Error=function(message)Q.recoveryCleanupErrors=(Q.recoveryCleanupErrors or 0)+1;Q.lastRecoveryCleanupError=tostring(message):sub(1,240);end,
 Cleaned=function()Q.recoveryCleanups=(Q.recoveryCleanups or 0)+1;end,
 Waiting=function()Q.recoveryCleanupRetries=(Q.recoveryCleanupRetries or 0)+1;end,
 Caught=function()Q.latchedDiveCatches=(Q.latchedDiveCatches or 0)+1;end});
local function keeperRepeatSeconds()return 0;end;
local function T()local I=Q.recovery;if not(I)then return;end;Q.recovery=nil;ownedRecovery.Release(I.lockName);end;local function I()ownedRecovery.Step();local B=Q.recovery;if not(B)then return;end;local O,M=os.clock(),E.Dive.Constants;if a[2]()then ownedRecovery.Caught(B,O);end;B.restoreAt=ownedRecovery.RestoreAt(B,M);if O<B.restoreAt then return;end;local u=(O-B.restoreAt)/M.MovementRestoreSeconds;if u>=1 then T();return;end;O=E.Dash.GetRestoreEase(u);pcall(E.Movement.SetMultiplier,B.lockName,{WalkSpeed=O,JumpHeight=O});if not(B.jumpFreed)then if u*M.MovementRestoreSeconds>=M.MovementRestoreSeconds-E.Dash.Constants.JumpRestoreLeadSeconds then B.jumpFreed=true;pcall(E.Movement.SetJumpStateBlocked,B.lockName,false);end;end;end;local function B(O,M)local u=Q.motionLease;if u then if M then if u~=M then return;end;end;else return;end;Q.motionLease=nil;M=u.controller;if Q.controller==M then Q.controller=nil;end;u.closed=true;if M then if O then pcall(M.Cancel);end;end;if u.lockHeld then u.lockHeld=false;if if O then not O else u.diveAt then T();Q.recovery={lockName=u.lockName,diveAt=u.diveAt,caughtAt=u.caughtAt,restoreAt=ownedRecovery.RestoreAt(u,E.Dive.Constants)};else ownedRecovery.Release(u.lockName);end;end;end;local function O()local M=Q.motionLease;if not(M)then return;end;if M.root.Parent then if a[3].Character~=M.character then B(true,M);return;end;else B(true,M);return;end;local u=M.controller;if u then if type(u.IsActive)=="function"then local C,V=pcall(u.IsActive);if C then if V==false then B(false,M);return;end;end;end;end;if os.clock()>=M.deadline then B(true,M);end;end;local function M()local u=Q.jump;if u then if not(u.latch)then return;end;else return;end;if not(y())then E.Movement.ReleaseJump();end;u.latch=false;end;local function u()local C=Q.jump;if C then if C.phase~="QUEUED"then return false;end;else return false;end;if not(y())then Q.jumpBlockOwned=true;local C,V=pcall(E.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",true),pcall(E.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",false);Q.jumpBlockOwned=not V;assert(C and V);end;M();Q.jump=nil;return true;end;local function C(V,w)local r=a[4].Running and a[5].AutoGoalkeeper and not Q.failed and a[3].Character==V and w.Health>0 and E.Match.IsGoalkeeperCharacter(V)and os.clock()>=Q.manualActionUntil;return r;end;local function V(character,root)
 local reason
 if E.Controllers.IsSuspended(character)then reason='character suspended'
 else
  local ragdoll
  if type(E.Ragdoll.IsLocallyRagdolled)=='function'then ragdoll=E.Ragdoll.IsLocallyRagdolled(a[3]);
  elseif type(E.Ragdoll.IsActorRagdolled)=='function'then ragdoll=E.Ragdoll.IsActorRagdolled(a[3],character);
  elseif type(E.Ragdoll.IsEnabled)=='function'then ragdoll=E.Ragdoll.IsEnabled(character);
  else reason='native ragdoll state unavailable';end;
  if ragdoll then reason='native ragdoll';
  elseif E.Freeze.IsFrozen()then reason='kickoff freeze';
  elseif E.Replay.IsActive()then reason='goal replay';
  elseif E.Slide.IsSlideTackling()then reason='slide tackle active';
  elseif E.Dodge.IsDribbling()then reason='dribble active';
  elseif E.Dive.IsDiveConstraintActive(root)then reason='native Dive constraint active';
  elseif E.Locks.HasGoalkeeperDiveBlock(a[3],E.Renderer.GetVolleyLockUserId())then reason='native action or volley lock';
  else
   local sources=E.Movement.GetZeroWalkSpeedSources();
   if #sources>0 then reason='zero movement: '..table.concat(sources,',');end;
  end;
 end;
 Q.lastActionBlock=reason;
 return reason~=nil;
end;
local function w(r,n)local Z=E.Practice.GetDefendedGoalPart();local P,L;if Z then else P=E.Teams.GetActorTeamName(a[3]);if not(P)then return nil;end;local F=a[6]:FindFirstChild("Map");local t=F and(F:FindFirstChild("Data"));local F,b=t and(t:FindFirstChild(P)),t and t:FindFirstChild(E.Match.GetOpposingTeamName(P));Z,L=F and(F:FindFirstChild("Goal")),b and(b:FindFirstChild("Goal"));end;if Z then if not(Z:IsA("BasePart"))then return nil;end;else return nil;end;local F;if L and(L:IsA("BasePart"))then F=p(L.Position-Z.Position);else local L=Q.goalBasis[Z];if L and L.frame==Z.CFrame then F=L.forward;else F=p(Z.Size.X<Z.Size.Z*0.5 and Z.CFrame.RightVector or Z.CFrame.LookVector);local t=r.Position-Z.Position;F=if(if math.abs(U(t):Dot(F))<0.3 then if n then if n.Position then n.Position-Z.Position else t else t else t):Dot(F)<0 then-F else F;F=if L then if L.forward:Dot(F)<0 then-F else F else F;Q.goalBasis[Z]={frame=Z.CFrame,forward=F};end;end;return{goal=Z,team=P,forward=F,right=Vector3.new(-F.Z,0,F.X)};end;local function r(n,Z)Z=Z or n.right;local P,L=n.goal.CFrame,n.goal.Size;return math.max(0.5,(math.abs(P.RightVector:Dot(Z))*L.X+math.abs(P.UpVector:Dot(Z))*L.Y+math.abs(P.LookVector:Dot(Z))*L.Z)*0.5);end;local function n(Z,P)if E.Practice.IsActive()then return true;end;local L,F=E.Teams.GetActorTeamName(a[3]),E.Teams.GetActorTeamName(Z);return L~=nil and F~=nil and L~=F and not E.Match.IsGoalkeeperCharacter(P);end;local function Z(P)local L;if P.team then L=P.goal.Parent;else local F=a[6]:FindFirstChild("Lobby");L=F and(F:FindFirstChild("Practice"));end;P=L and(L:FindFirstChild("Goalkeeper"));return P and P:IsA("BasePart")and P or nil;end;local function P(L,F)local t=L.CFrame:PointToObjectSpace(F);return math.abs(t.X)<=L.Size.X*0.5 and math.abs(t.Z)<=L.Size.Z*0.5;end;local function L(F,t,b,h,l)if U(b.Position-t.Position).Magnitude>J.ClaimRange then return nil;end;t=b.Position-F.goal.Position;local A=t:Dot(F.forward);if A<r(F,F.forward)then return nil;end;local D=Z(F);if D then if not(P(D,b.Position))then return nil;end;elseif A>J.RushGoalDepth then return nil;elseif math.abs(t:Dot(F.right))>r(F)+2 then return nil;end;D=E.Physics.GetStateAtTime(b,l+J.ClaimSettleSeconds,h,{});if U(D.Position-b.Position).Magnitude>J.ClaimDrift then return nil;end;return D.Position;end;local function F(t,b,h,l,A)if U(h.Position-b.Position).Magnitude>J.DetectionRange then return false;end;if h.Velocity:Dot(t.forward)>2 then return false;end;b=Z(t);local D=b and{CFrame=b.CFrame,Size=Vector3.new(b.Size.X,100,b.Size.Z)}or{CFrame=CFrame.lookAt(t.goal.Position+t.forward*J.RushGoalDepth*0.5,t.goal.Position+t.forward*(J.RushGoalDepth*0.5+1)),Size=Vector3.new(r(t)*2+4,100,J.RushGoalDepth)};return E.Physics.GetFirstBoxEntry(h,l,D,A,J.PredictionHorizon)~=nil;end;local function t(b)local h=b.goal;local l=h.CFrame:VectorToObjectSpace(b.forward);local function b(A)local D=math.abs(A)>0.7 and J.MissFrontStuds*2 or a[5].KeeperMissMargin*2;return D;end;return{CFrame=h.CFrame,Size=h.Size+Vector3.new(b(l.X),b(l.Y),(b(l.Z)))};end;local function b(h,l)local A,D;if j(l.FlightStartedAt)then A,D="flight:",l.FlightStartedAt;else if j(l.ActionId)then A,D="action:",l.ActionId;else A,D="legacy:",l.StartedAt;end;end;if G.ballId~=h or G.kind~=A or G.value~=D then G.ballId=h;G.kind=A;G.value=D;G.key=tostring(h)..":"..A..tostring(D);end;return G.key;end;local function G()local h,l=E.Renderer.GetMatchBallId(),E.Renderer.GetOwnedUserId();if l~=nil then return{phase="OWNED",ballId=h,owner=l};end;local l,A=E.Renderer.GetAuthoritativeMovementState();if l then if not(A)then return{phase="UNAVAILABLE",ballId=h};end;else return{phase="UNAVAILABLE",ballId=h};end;if W(l.Position)then if not(W(l.Velocity))then return{phase="INVALID",ballId=h};end;else return{phase="INVALID",ballId=h};end;return{phase=l.VolleyUserId and"VOLLEY"or"MOVEMENT",state=l,world=A,ballId=h,flightKey=b(h,l)};end;-- Snapshot the same physical inputs used by native Physics.GetStateAtTime.
-- Initial* anchors take precedence: advancing a sampled display position must
-- not continuously cancel a valid queued save. Values are copied, not aliased.
local function keeperMotionSnapshot(state,world)
 return {
  position=state.InitialPosition or state.Position,
  velocity=state.InitialVelocity or state.Velocity,
  spin=state.InitialSpin or state.Spin or Vector3.zero,
  startedAt=state.StartedAt or state.UpdatedAt,
  mode=state.Mode,groundNormal=state.GroundNormal,groundSolid=state.GroundSolidIndex,
  rules=Q.flightRulesRevision or 0,world=world,raw=table.clone(state),
  identified=j(state.MovementSequence)or j(state.ActionId)or j(state.FlightStartedAt),
 }
end
-- Server replication may advance the integration origin without changing the
-- flight. Accept that only when native physics reproduces the new origin.
-- A real deflection, changed spin, mode or boundary still retires the old plan.
local function keeperSameMotion(left,right)
 if left==right then return true end
 if not left or not right then return false end
 if left.mode~=right.mode or left.groundNormal~=right.groundNormal
  or left.groundSolid~=right.groundSolid or left.rules~=right.rules
  or left.world~=right.world then return false end
 if left.position==right.position and left.velocity==right.velocity
  and left.spin==right.spin and left.startedAt==right.startedAt then return true end
 if left.mode~='Airborne'or not left.world or not left.identified or not right.identified
  or not j(left.startedAt)or not j(right.startedAt)then return false end
 local dt=right.startedAt-left.startedAt
 if dt<=0 or dt>.15 then return false end
 local cached=left.rebaseCheck
 if cached and cached.at==right.startedAt and cached.position==right.position
  and cached.velocity==right.velocity and cached.spin==right.spin then return cached.accepted end
 Q.rebasePhysicsReads=(Q.rebasePhysicsReads or 0)+1
 local ok,predicted=pcall(E.Physics.GetStateAtTime,left.raw,right.startedAt,left.world,{})
 local accepted=false
 if ok and type(predicted)=='table'and predicted.Mode==right.mode
  and W(predicted.Position)and W(predicted.Velocity)then
  local spin=predicted.Spin or predicted.InitialSpin
  -- Tight numerical tolerance, not a wider interception/contact allowance.
  accepted=W(spin)and(predicted.Position-right.position).Magnitude<=.01
   and(predicted.Velocity-right.velocity).Magnitude<=.05
   and(spin-right.spin).Magnitude<=.01
 end
 left.rebaseCheck={at=right.startedAt,position=right.position,velocity=right.velocity,spin=right.spin,accepted=accepted}
 if accepted then Q.equivalentRebases=(Q.equivalentRebases or 0)+1 end
 return accepted
end
local function keeperValidState(state)
 if type(state)~='table' or not W(state.Position)or not W(state.Velocity)then return false end
 for _,key in {'InitialPosition','InitialVelocity','InitialSpin','Spin','GroundNormal'}do
  if state[key]~=nil and not W(state[key])then return false end
 end
 for _,key in {'StartedAt','UpdatedAt','FlightStartedAt','Radius'}do
  if state[key]~=nil and not j(state[key])then return false end
 end
 return state.Radius==nil or state.Radius>0
end
local function b(state,world)
 if not keeperValidState(state)then return nil end
 if not world then local _,currentWorld=E.Renderer.GetAuthoritativeMovementState();world=currentWorld end
 return {movementSequence=j(state.MovementSequence)and state.MovementSequence or nil,
  actionId=j(state.ActionId)and state.ActionId or nil,
  flightStartedAt=j(state.FlightStartedAt)and state.FlightStartedAt or nil,
  radius=j(state.Radius)and state.Radius or nil,
  blockedGoalTeam=state.BlockedGoalTeamName,lastKickerUserId=state.LastKickerUserId,
  lastPassType=state.LastPassType,lastKickerTeam=state.LastKickerTeamName,
  lastKickKind=state.LastKickKind,motion=keeperMotionSnapshot(state,world)}
end
local function h(left,right)
 if left==right then return true end
 if not left or not right then return false end
 return left.movementSequence==right.movementSequence and left.actionId==right.actionId
  and left.flightStartedAt==right.flightStartedAt and left.radius==right.radius
  and left.blockedGoalTeam==right.blockedGoalTeam and left.lastKickerUserId==right.lastKickerUserId
  and left.lastPassType==right.lastPassType and left.lastKickerTeam==right.lastKickerTeam
  and left.lastKickKind==right.lastKickKind and keeperSameMotion(left.motion,right.motion)
end
local function l(frame,ball)
 if not frame.sourceTrajectory then return false end
 return not h(frame.sourceTrajectory,b(ball.state,ball.world))
end

local function A(D)local e=(D.near or j(D.eta)and D.eta<=J.UrgentShotSeconds)and J.CloseShotPlannerHz or J.PlannerHz;local k=(D.plannerAnchor or D.readClock)+1/e;return if j(D.launchAt)then math.min(k,D.launchAt)else k;end;local function D(e,k)e.launchAt=k and k.kind=="DIVE"and j(k.delay)and k.delay>0 and e.readClock+k.delay or nil;end;local function e(k)local fE=k.LastKickerUserId;if a[5].KeeperFriendCheck then if type(fE)~="number"then return false;elseif fE<=0 then return false;elseif fE==a[3].UserId then return false;end;else return false;end;k=a[7][fE];if k==nil then a[7][fE]="Pending";task.spawn(function()local aE,KE=pcall(a[3].IsFriendsWithAsync,a[3],fE);if a[4].Running then a[7][fE]=aE and KE==true;end;end);return false;end;return k==true;end;local function keeperReserveSeconds()
 local ms=a[5].KeeperSaveReserveMs;
 if not j(ms)then ms=45;end;
 return math.clamp(ms,0,200)/1000;
end;
local function k(fE,aE,KE)
 J.GoalMarginSeconds=keeperReserveSeconds();
 local SE,_E=os.clock(),G();if _E.phase~="MOVEMENT"then return nil;end;local YE,dE=_E.state,_E.world;if not keeperValidState(YE)then Q.invalidTrajectoryReads=(Q.invalidTrajectoryReads or 0)+1;return nil;end;local vE=w(aE,YE);if not(vE)then return nil;end;local xE=E.Clock.GetSmoothedServerTime();if not(j(xE))then return nil;end;if j(YE.UpdatedAt)and YE.UpdatedAt>xE+0.1 or j(YE.StartedAt)and YE.StartedAt>xE+0.1 then
 Q.futureTrajectoryReads=(Q.futureTrajectoryReads or 0)+1;return nil;
end;
if j(YE.UpdatedAt)then xE=math.max(xE,YE.UpdatedAt);end;
if j(YE.StartedAt)then xE=math.max(xE,YE.StartedAt);end;local keeperDiveDistance=type(E.Dive.GetDistance)=='function'and E.Dive.GetDistance(fE)or E.Dive.Constants.Distance;
if keeperDiveDistance~=nil and(not j(keeperDiveDistance)or keeperDiveDistance<0)then return nil;end;
local sE,RE=a[5].KeeperStyle=="Legit",0;if sE then local cE,mE=pcall(a[3].GetNetworkPing,a[3]);RE=cE and j(mE)and math.clamp(mE*0.5+0.015,0.05,0.15)or 0.065;xE=xE+RE;else end;local cE=E.Physics.GetStateAtTime(YE,xE,dE,{});if type(cE)~="table"then return nil;elseif W(cE.Position)then if not(W(cE.Velocity))then return nil;end;else return nil;end;local mE=cE.Radius or E.Physics.BallRadius;if j(mE)then if mE<=0 then return nil;end;else return nil;end;local JE,EE,QE,GE,UE,NE,gE=e(YE),YE.LastKickerUserId==a[3].UserId or vE.team~=nil and YE.LastKickerTeamName==vE.team,YE.LastKickKind==E.Actions.Kinds.RainbowFlick,YE.LastKickKind==E.Actions.KickKinds.Pass or YE.LastPassType~=nil and YE.LastPassType~=E.Actions.PassTypes.Shot;if JE then else if vE.team and YE.BlockedGoalTeamName==vE.team and type(E.Match.AreOwnGoalsEnabled)=="function"and not E.Match.AreOwnGoalsEnabled()then else local e,zE=E.Prediction.GetGoalCrossing(cE,dE,vE.goal,xE,E.Prediction.Constants.GoalCrossingMaximumPredictionSeconds);local jE=e==nil and a[5].KeeperReactToMisses;if a[5].KeeperReactToMisses and(jE or e~=nil and sE)then if EE then UE,NE=e,zE;else if GE then UE,NE=e,zE;else if QE then UE,NE=e,zE;else if U(cE.Velocity).Magnitude>=J.MissMinimumSpeed then if cE.Velocity:Dot(vE.forward)<0 then local jE,WE=E.Physics.GetFirstBoxEntry(cE,dE,t(vE),xE,J.PredictionHorizon);if jE~=nil and(e==nil or j(WE)and j(zE)and WE>xE and WE<zE-J.LegitBounceGap)then local t=true;UE,NE,gE=jE,WE,t;else UE,NE=e,zE;end;else UE,NE=e,zE;end;else UE,NE=e,zE;end;end;end;end;else UE,NE=e,zE;end;end;end;if UE~=nil then if W(UE)then if not(j(NE))then return nil;end;else return nil;end;end;local t,e=UE and NE-xE or nil,not sE;local zE=(if sE then e else not JE)and(if t then t>J.PredictionHorizon else not t)and L(vE,aE,cE,dE,xE)or nil;local L,jE,WE=(if sE then e else not JE)and not EE and not zE and(if t then t>J.PredictionHorizon else not t)and(F(vE,aE,cE,dE,xE)),E.Controllers.GetHumanoidState(fE,KE),E.Grounding.GetStandingY(KE,aE);WE=if j(WE)then WE else aE.Position.Y;e=a[6].CurrentCamera;JE={diveDistance=keeperDiveDistance,character=fE,root=aE,humanoid=KE,rootCF=aE.CFrame,legit=sE,lead=RE,cameraCF=e and e.CFrame or aE.CFrame,look=p(aE.CFrame.LookVector),velocity=aE.AssemblyLinearVelocity,movementVelocity=U(E.Controllers.GetLocomotionVelocity(fE,KE)),floorY=WE,landed=E.Controllers.IsLanded(fE,KE),receiveAirborne=jE==Enum.HumanoidStateType.Jumping or jE==Enum.HumanoidStateType.Freefall,jumpSpeed=KE.UseJumpPower and KE.JumpPower or math.sqrt(math.max(0,2*a[6].Gravity*KE.JumpHeight)),gravity=a[6].Gravity,state=cE,source=YE,world=dE,at=xE,readClock=SE,sourceTrajectory=b(YE,dE),lastKickerUserId=YE.LastKickerUserId,flick=QE,flickControlUntil=QE and(j(YE.FlightStartedAt)and YE.FlightStartedAt or xE)+E.Flick.Constants.SelfDeliveryControlSeconds or nil,pass=GE,ownThrow=YE.LastKickerUserId==a[3].UserId and YE.LastPassType==E.Actions.PassTypes.Throw,context=vE,ballId=_E.ballId,flightKey=_E.flightKey,goalPosition=UE,goalTime=NE,miss=gE,eta=t or(zE or L)and math.huge or nil,loose=zE~=nil,settle=zE,intercept=L,near=U(cE.Position-aE.Position).Magnitude<=J.CoverageRange,radius=mE};return JE;end;
-- Final read is deliberately cheap: authoritative state/identity and the same
-- native physical signature, not another trajectory search or visual sample.
local function keeperFinalFlightCurrent(frame)
 local elapsed=os.clock()-frame.readClock
 local reason
 if elapsed<0 or elapsed>.09 then
  reason='flight calculation expired'
 elseif frame.goalPosition and j(frame.eta)and frame.eta<=elapsed then
  reason='goal crossing already elapsed'
 elseif frame.diveDistance~=nil and type(E.Dive.GetDistance)=='function'
  and E.Dive.GetDistance(frame.character)~=frame.diveDistance then
  reason='native Dive distance changed'
 else
  local ball=G()
  if ball.phase~='MOVEMENT' then reason='ball no longer in released flight'
  elseif ball.ballId~=frame.ballId or ball.flightKey~=frame.flightKey then reason='ball or flight changed'
  elseif ball.world~=frame.world then reason='boundary world changed'
  elseif l(frame,ball)then reason='physical trajectory changed'
  end
 end
 if reason then
  Q.finalFlightRejects=(Q.finalFlightRejects or 0)+1
  Q.lastFinalFlightRejection=reason
  Q.lastFrame=nil;Q.keeperWait=nil;Q.lockThreat=nil;Q.nextPlanAt=0
  return false
 end
 return true
end

local function L(F,t)local e=if F.landed then 0 else math.max(F.floorY-F.rootCF.Position.Y,F.velocity.Y*t-0.5*F.gravity*t*t);return F.rootCF+F.movementVelocity*t+Vector3.new(0,e,0);end;local function F(t)if not(t.receiveAirborne)then return 0;end;local e,fE=math.max(0,t.rootCF.Position.Y-t.floorY),t.velocity.Y;if t.gravity>0 then local aE=math.sqrt(fE*fE+2*t.gravity*e);if fE<0 then return 2*e/(aE-fE);end;return(fE+aE)/t.gravity;end;return fE<0 and e/-fE or math.huge;end;local function t(e,fE,aE)local KE=math.max(0,fE-aE);aE=math.max(0,e.jumpSpeed*KE-0.5*e.gravity*KE*KE);return e.rootCF+e.movementVelocity*fE+Vector3.new(0,aE,0);end;local function e(fE)local aE=fE.assist;return aE and aE.YawRadians~=0 and E.Dive.RotateFlatDirection(fE.direction,aE.YawRadians)or fE.direction;end;local keeperCarrierDirection=e;local function fE(aE,KE,SE)local _E,YE,dE=math.max(0,SE-KE.delay),KE.assist,E.Dive.Constants;local vE,xE,sE,RE=(aE.carrierDistance or aE.diveDistance or dE.Distance)+(YE and YE.ExtraDistance or 0),YE and YE.InitialVerticalVelocity or dE.InitialVerticalVelocity,YE and YE.Gravity or dE.GravityStudsPerSecondSquared,e(KE);SE,dE=E.Dive.GetTravel(_E*(YE and YE.TravelScale or 1),vE),math.max(aE.floorY-KE.origin.Position.Y,xE*_E+0.5*sE*_E*_E);return KE.origin+RE*SE+Vector3.new(0,dE,0);end;local function aE(KE,SE,_E)if SE.kind=="HOLD"then return L(KE,_E);end;if SE.kind=="JUMP"then return t(KE,_E,SE.queueDelay);end;return fE(KE,SE,_E);end;local function KE(SE,_E)local YE={{t=0,p=SE.state.Position}};if j(_E)then if _E<=0 then return YE;end;else return YE;end;local dE=J.SampleStep;dE=if SE.eta then if SE.eta<=J.UrgentShotSeconds then math.min(dE,0.005)else dE else dE;local vE,xE,sE,RE,cE={},{},0,false,SE.state;while sE<_E-1.0E-6 do sE=math.min(_E,sE+dE);if RE then else cE=E.Physics.GetStateAtTime(cE,SE.at+sE,SE.world,cE==vE and xE or vE);RE=cE.Mode=="Resting"and type(E.Physics.IsStateSettled)=="function"and E.Physics.IsStateSettled(cE,SE.world);end;table.insert(YE,{t=sE,p=cE.Position});end;return YE;end;local function SE(_E,YE)return{Size=_E.Size+Vector3.new(YE,YE,YE),CFrameOffset=_E.CFrameOffset,Shape=_E.Shape};end;local function _E(YE,dE,vE)if dE.kind=="HOLD"then return E.Hitboxes.ExtendToFeet(vE and E.Hitboxes.GoalkeeperAirReceive or E.Hitboxes.Receive,YE.humanoid,YE.root);end;if dE.kind=="JUMP"then return E.Hitboxes.ExtendToFeet(E.Hitboxes.GoalkeeperAirReceive,YE.humanoid,YE.root);end;dE=SE(E.Hitboxes.AirReceive,math.max(E.Contacts.Constants.ContactPadding or 1.25,YE.radius*2));dE.Size=dE.Size+Vector3.zAxis*(E.Dive.Constants.SaveReachStuds*2);return dE;end;local function SE(YE,dE)local vE,xE=E.Hitboxes.AirReceive,E.Contacts.Constants.ContactPadding or 1.25;if(if vE then not W(vE.Size)else not vE)or vE.Size.X<=0 or vE.Size.Y<=0 or vE.Size.Z<=0 or not j(xE)then return nil,nil;elseif xE<0 then return nil,nil;elseif j(YE.radius)then if YE.radius<=0 then return nil,nil;elseif typeof(vE.CFrameOffset)~="CFrame"then return nil,nil;elseif W(vE.CFrameOffset.Position)then if typeof(dE.origin)~="CFrame"then return nil,nil;elseif not(W(dE.origin.Position))then return nil,nil;end;else return nil,nil;end;else return nil,nil;end;xE=math.max(1.25,xE,YE.radius*2);local sE,RE=(vE.Size+Vector3.new(xE,xE,xE)+Vector3.zAxis*(E.Dive.Constants.SaveReachStuds*2))*0.5,CFrame.lookAt(dE.origin.Position,dE.origin.Position+e(dE));YE=RE*vE.CFrameOffset;local xE,cE,mE,JE=YE.RightVector,YE.UpVector,YE.LookVector,RE:VectorToWorldSpace(vE.CFrameOffset.Position);if W(xE)then if W(cE)then if W(mE)then if not(W(JE))then return nil,nil;end;else return nil,nil;end;else return nil,nil;end;else return nil,nil;end;vE=dE.origin.Position;RE=0.01+math.max(math.abs(vE.X),math.abs(vE.Y),math.abs(vE.Z))*1.0E-6;vE=Vector3.new(math.abs(xE.X)*sE.X+math.abs(cE.X)*sE.Y+math.abs(mE.X)*sE.Z+RE,math.abs(xE.Y)*sE.X+math.abs(cE.Y)*sE.Y+math.abs(mE.Y)*sE.Z+RE,math.abs(xE.Z)*sE.X+math.abs(cE.Z)*sE.Y+math.abs(mE.Z)*sE.Z+RE);if not(W(vE))then return nil,nil;end;return JE,vE;end;local function YE(dE,vE,xE,sE)local RE=vE.kind=="DIVE"or vE.kind=="JUMP_DIVE";local cE,mE=RE and vE.delay or(vE.kind=="JUMP"and vE.queueDelay+J.SampleStep or 0),math.min(dE.eta-J.GoalMarginSeconds,RE and vE.delay+E.Dive.Constants.SaveWindowSeconds or J.PredictionHorizon);mE=if vE.kind=="JUMP"then if dE.gravity>0 then math.min(mE,vE.queueDelay+2*dE.jumpSpeed/dE.gravity)else mE else mE;if mE<=cE then return nil;end;local JE,EE=_E(dE,vE),vE.kind=="HOLD"and F(dE)or 0;local QE,GE,UE,NE,gE=EE>0 and _E(dE,vE,true)or nil,math.huge;if RE then local _E,zE=SE(dE,vE);gE={BallRadius=dE.radius,DiveDirection=e(vE)};UE,NE=_E,zE;else end;local SE,_E,zE=#xE;local jE;local WE,pE=0;for HE=2,SE,1 do local SE,yE=xE[HE-1],xE[HE];if yE.t>cE then if SE.t<mE then local xE,oE=math.max(cE,SE.t),math.min(mE,yE.t);local cE,iE,XE,qE,TE,IE=_E,zE,GE,jE,WE,pE;while xE<oE do HE=QE~=nil and xE<EE;local BE,OE,ME=HE and math.min(oE,EE)or oE,HE and QE or JE,yE.t-SE.t;local JE,QE,oE,uE=SE.p:Lerp(yE.p,(xE-SE.t)/ME),SE.p:Lerp(yE.p,(BE-SE.t)/ME),cE==xE and iE or aE(dE,vE,xE),aE(dE,vE,BE);ME=nil;local aE=true;if NE then if UE then local SE=QE-uE.Position-UE;local vE,CE,VE,wE=math.max(math.abs(SE.X)-NE.X,0),math.max(math.abs(SE.Y)-NE.Y,0),math.max(math.abs(SE.Z)-NE.Z,0),math.max(XE,1.0E-4);local rE=not(vE*vE+CE*CE+VE*VE>wE*wE);ME,aE=SE,rE;else end;else end;if aE and(if RE then QE.Y-uE.Position.Y<=E.Dive.Constants.MaximumSaveHeight else not RE)then local aE=RE and CFrame.lookAt(uE.Position,uE.Position+gE.DiveDirection)or uE;local SE,vE=E.Hitboxes.GetMissVector(aE*OE.CFrameOffset,OE,QE);if SE.Magnitude<XE then XE,qE=SE.Magnitude,BE;else end;if SE.Magnitude<1.0E-4 then aE=OE.Size*0.5;local SE=math.sqrt((vE.X/aE.X)^2+(vE.Z/aE.Z)^2);TE=math.max(TE,1-math.max(SE,math.abs(vE.Y/aE.Y)));else end;else end;local aE;if RE then local SE=if IE then xE<IE else not IE;if SE then if NE then if UE then if ME then local vE=JE-oE.Position-UE;SE=not(vE.X>NE.X and ME.X>NE.X or vE.X<-NE.X and ME.X<-NE.X or vE.Y>NE.Y and ME.Y>NE.Y or vE.Y<-NE.Y and ME.Y<-NE.Y or vE.Z>NE.Z and ME.Z>NE.Z or vE.Z<-NE.Z and ME.Z<-NE.Z);else end;else end;else end;else end;if SE then if gE then gE.StartRootCFrame=oE;gE.EndRootCFrame=uE;local SE=E.Contacts.FindDiveSaveContact(a[3],JE,QE,gE);aE=SE and SE.Alpha;else end;else end;else N.CFrame=uE;aE=E.Hitboxes.GetSegmentEnterAlpha(N,OE,JE+uE.Position-oE.Position,QE);end;if j(aE)then if aE>=0 then if aE<=1 then oE=xE+(BE-xE)*aE;if if HE then oE<EE else not HE then if oE<dE.eta-J.GoalMarginSeconds-1.0E-6 then IE=IE and math.min(IE,oE)or oE;JE=0;XE=JE;else end;else end;else end;else end;else end;xE,cE,iE=BE,BE,uE;end;_E,zE,GE,jE,WE,pE=cE,iE,XE,qE,TE,IE;else end;else end;if yE.t>=mE then break;end;end;if sE then if pE then if GE==math.huge then return nil;end;else return nil;end;elseif GE==math.huge then return nil;end;return{time=pE,miss=GE,clearance=math.max(0,WE),closest=pE or jE};end;local function aE(SE)if SE.legit then return SE.cameraCF,SE.look;end;return CFrame.lookAt(SE.rootCF.Position,SE.rootCF.Position+SE.context.forward),SE.context.forward;end;local function SE(_E)local dE=_E.sides;if dE then else local vE,xE,sE,RE=-math.huge,"R",math.huge,"L";for cE,mE in s,nil,nil do cE=E.Dive.GetWorldDirection(E.Dive.GetDirectionChoiceByName(mE),_E.cameraCF,_E.look):Dot(_E.context.right);if cE>vE then vE,xE=cE,mE;else end;if cE<sE then sE,RE=cE,mE;else end;end;dE={RE,xE};_E.sides=dE;end;return dE;end;local function _E(dE)if dE.legit then return SE(dE);end;local SE=x[a[5].KeeperDiveFilter];if SE then return SE;end;if a[5].KeeperBackRecovery then if not(dE.ownThrow)then local SE,vE=dE.state.Position,dE.rootCF.Position;if(SE-vE):Dot(dE.context.forward)<-1 then return v;elseif SE.Y-vE.Y>E.Hitboxes.AirReceive.Size.Y*0.5 then return v;elseif dE.eta then if dE.eta<=J.UrgentShotSeconds then return v;end;end;end;end;return d;end;local function SE(dE,vE,xE,sE)local RE,cE=aE(dE);local mE=E.Dive.GetDirectionChoiceByName(sE);return{kind=vE,delay=xE,name=sE,choice=mE,direction=E.Dive.GetWorldDirection(mE,RE,cE),origin=vE=="JUMP_DIVE"and t(dE,xE,Q.queueEstimate)or L(dE,xE),basis=RE,queueDelay=Q.queueEstimate};end;local function L(t,dE)if t.kind=="HOLD"then return-10;end;local vE=t.kind=="JUMP_DIVE"and 2 or(t.kind=="JUMP"and 0.9 or 1);return(if t.name=="B"then vE+0.18 else if t.name=="LB"then vE+0.18 else if t.name=="RB"then vE+0.18 else vE)+t.delay*0.8-dE.clearance*0.7+dE.time*0.05;end;local function t(dE,vE)local xE=dE.lead or 0;local sE=E.Assist.GetAssist(xE>0 and dE.source or dE.state,dE.world,{CFrame=vE.origin,Position=vE.origin.Position,Parent=dE.character},vE.direction,dE.at+vE.delay-xE);if not(sE)then return nil;end;sE=table.clone(sE);if vE.kind=="DIVE"then if vE.delay==0 then E.Assist.DropBlockedLaunchYaw(dE.root,vE.direction,sE);end;end;return sE;end;local function dE(vE,xE,sE,RE,cE,mE)local JE=mE or(SE(vE,xE,sE,RE));JE.useAssist=false;local EE;if mE then EE=JE.rawContact;JE.rawContact=nil;else EE=YE(vE,JE,cE,false);if xE=="DIVE"then if sE==0 then vE.immediate=vE.immediate or{};vE.immediate[RE]=EE or false;end;end;end;mE=nil;if EE then if EE.time then JE.contact=EE;JE.score=L(JE,EE);mE=JE;else end;else end;RE=EE and EE.miss<=J.AssistReachLimit and t(vE,JE);if RE then xE=table.clone(JE);xE.assist=RE;xE.useAssist=true;sE=YE(vE,xE,cE,true);if sE then xE.contact=sE;xE.score=L(xE,sE);mE=if mE then if vE.legit then xE else if xE.score<mE.score-0.001 then xE else mE else xE;else mE=if vE.legit then nil else mE;end;else end;return mE;end;local function vE(xE,sE)if xE.score~=sE.score then return xE.score<sE.score;end;if xE.contact.time~=sE.contact.time then return xE.contact.time<sE.contact.time;end;return(xE.name or xE.kind)<(sE.name or sE.kind);end;local function xE(sE,RE)local cE,mE=sE.rawMiss+(sE.kind=="JUMP_DIVE"and 0.1 or 0)+sE.delay*0.2,RE.rawMiss+(RE.kind=="JUMP_DIVE"and 0.1 or 0)+RE.delay*0.2;if cE~=mE then return cE<mE;end;return sE.name<RE.name;end;local function sE(RE,cE,mE)local JE,EE,QE,GE=E.Hitboxes.AirReceive,E.Assist.Constants and E.Assist.Constants.MaximumExtraReachStuds,(RE.diveDistance or E.Dive.Constants.Distance),E.Contacts.Constants.ContactPadding or 1.25;local UE=j(EE);if(if UE then EE<0 else not UE)or not j(QE)or QE<0 or not j(GE)then return true;elseif GE<0 then return true;elseif j(RE.radius)then if RE.radius<=0 then return true;elseif j(mE)then if mE<=0 then return true;elseif W(RE.rootCF.Position)then if W(RE.movementVelocity)then if JE then if W(JE.Size)then if JE.Size.X<=0 then return true;elseif JE.Size.Y<=0 then return true;elseif JE.Size.Z<=0 then return true;elseif typeof(JE.CFrameOffset)~="CFrame"then return true;elseif W(JE.CFrameOffset.Position)then if#cE<2 then return true;end;else return true;end;else return true;end;else return true;end;else return true;end;else return true;end;else return true;end;else return true;end;GE=math.max(1.25,GE,RE.radius*2);local NE,gE=QE+EE+(JE.Size+Vector3.new(GE,GE,GE)).Magnitude*0.5+JE.CFrameOffset.Position.Magnitude+E.Dive.Constants.SaveReachStuds+0.05,RE.rootCF.Position;JE=gE+RE.movementVelocity*mE;if j(NE)then if not(W(JE))then return true;end;else return true;end;UE,EE,RE,mE=math.huge,-math.huge,math.huge;mE=-math.huge;for QE,GE in cE,nil,nil do QE=GE.p;if not(W(QE))then return true;end;UE,EE,RE=math.min(UE,QE.X),math.max(EE,QE.X),math.min(RE,QE.Z);mE=math.max(mE,QE.Z);end;return not(EE<math.min(gE.X,JE.X)-NE or UE>math.max(gE.X,JE.X)+NE or mE<math.min(gE.Z,JE.Z)-NE or RE>math.max(gE.Z,JE.Z)+NE);end;local function RE(cE,mE,JE)local EE,QE=E.Hitboxes.AirReceive,E.Assist.Constants or{};local GE,UE,NE=(cE.diveDistance or E.Dive.Constants.Distance)+(QE.MaximumExtraReachStuds or 0),math.max(1.25,E.Contacts.Constants.ContactPadding or 1.25,cE.radius*2),EE.CFrameOffset.Position;local gE,zE=Vector2.new(EE.Size.X+UE,EE.Size.Z+UE).Magnitude*0.5+Vector2.new(NE.X,NE.Z).Magnitude+E.Dive.Constants.SaveReachStuds+0.55+cE.movementVelocity.Magnitude*0.4,math.sin(math.rad(math.clamp(QE.MaximumYawDegrees or 90,0,90)));if j(gE)then if j(GE)then if not(j(zE))then return mE;end;else return mE;end;else return mE;end;EE,NE,QE=U(cE.rootCF.Position),aE(cE);cE={};for aE,jE in mE,nil,nil do UE=U(E.Dive.GetWorldDirection(E.Dive.GetDirectionChoiceByName(jE),NE,QE));aE=UE.Magnitude<0.001;if aE then table.insert(cE,jE);else UE=UE.Unit;for mE,QE in JE,nil,nil do mE=U(QE.p)-EE;QE=math.clamp(mE:Dot(UE),0,GE);if(mE-UE*QE).Magnitude<=gE+QE*zE then aE=true;break;end;end;if aE then table.insert(cE,jE);end;end;end;return cE;end;local function aE(cE,mE)local JE=cE.airborne and math.max(cE.floor-cE.cf.Position.Y,cE.velocity.Y*mE-0.5*cE.gravity*mE*mE)or 0;return cE.cf+cE.horizontal*mE+Vector3.new(0,JE,0);end;local function cE(mE,JE,EE,QE,GE)if JE==mE.character then return nil;elseif JE.Parent then if E.Motion.GetContext(JE)~=E.Motion.GetContext(mE.character)then return nil;end;else return nil;end;local UE,NE=JE:FindFirstChildOfClass("Humanoid"),type(E.Motion.GetQueryRoot)=="function"and E.Motion.GetQueryRoot(JE)or JE:FindFirstChild("HumanoidRootPart");if UE then if UE.Health<=0 then return nil;elseif NE then if not(NE.Parent)then return nil;end;else return nil;end;else return nil;end;EE=EE or E.Actors.GetFromCharacter(JE);if E.Ragdoll.IsActorRagdolled(EE,JE)then return nil;end;local gE,zE=E.Motion.GetCFrame(JE),E.Motion.GetVelocity(JE)or NE.AssemblyLinearVelocity;if typeof(gE)~="CFrame"then return nil;elseif W(gE.Position)then if not(W(zE))then return nil;end;else return nil;end;local jE=E.Controllers.GetHumanoidState(JE,UE);local WE,pE=jE==Enum.HumanoidStateType.Jumping or jE==Enum.HumanoidStateType.Freefall,E.Grounding.GetStandingY(UE,NE);pE=if j(pE)then pE else gE.Position.Y;jE={cf=gE,velocity=zE,horizontal=U(zE),floor=pE,airborne=WE,gravity=math.max(0,mE.gravity)};local HE,yE,oE=WE and F({receiveAirborne=true,rootCF=gE,velocity=zE,floorY=pE,gravity=jE.gravity})or 0,E.Hitboxes.ExtendToFeet(E.Hitboxes.Receive,UE,NE),WE and E.Hitboxes.ExtendToFeet(E.Match.IsGoalkeeperCharacter(JE)and E.Hitboxes.GoalkeeperAirReceive or E.Hitboxes.AirReceive,UE,NE)or nil;JE=oE or yE;N.CFrame=gE;UE,NE,WE=EE and j(EE.UserId)and EE.UserId==mE.lastKickerUserId and E.Hitboxes.ContainsPoint(N,JE,QE[1].p),JE.Size.Magnitude*0.5+JE.CFrameOffset.Position.Magnitude,aE(jE,GE).Position;local F,mE,EE,pE,iE=math.min(gE.Position.X,WE.X)-NE,math.max(gE.Position.X,WE.X)+NE,math.min(gE.Position.Z,WE.Z)-NE,math.max(gE.Position.Z,WE.Z)+NE,false;for XE=2,#QE,1 do JE,gE=QE[XE-1],QE[XE];if JE.t>=GE then break;end;if math.max(JE.p.X,gE.p.X)>=F and math.min(JE.p.X,gE.p.X)<=mE and math.max(JE.p.Z,gE.p.Z)>=EE and math.min(JE.p.Z,gE.p.Z)<=pE then iE=true;break;end;end;if not(iE)then return nil;end;for iE=2,#QE,1 do zE,JE=QE[iE-1],QE[iE];if zE.t>=GE then break;end;NE,gE=zE.t,math.min(GE,JE.t);while NE<gE do F=oE~=nil and NE<HE;EE,iE,pE=F and math.min(gE,HE)or gE,F and oE or yE,JE.t-zE.t;local QE,gE,yE,oE=zE.p:Lerp(JE.p,(NE-zE.t)/pE),zE.p:Lerp(JE.p,(EE-zE.t)/pE),aE(jE,NE),aE(jE,EE);N.CFrame=oE;if UE then UE=E.Hitboxes.ContainsPoint(N,iE,gE);else mE=E.Hitboxes.GetSegmentEnterAlpha(N,iE,QE+oE.Position-yE.Position,gE);if j(mE)then if mE>=0 then if mE<=1 then WE=NE+(EE-NE)*mE;if WE<GE then if F then if WE<HE then return WE;end;else return WE;end;end;end;end;end;end;NE=EE;end;end;return nil;end;local function N(F)if F.lockChecked then return F.lockTime;end;F.lockChecked=true;if F.source then if type(E.VolleyLock.Evaluate)~="function"then F.volleyScanUnavailable=true;return nil;end;else F.volleyScanUnavailable=true;return nil;end;local aE;for mE,JE in a[8]:GetPlayers()do mE=JE.Character;if JE~=a[3]then if mE then if mE.Parent then if n(JE,mE)then local EE,QE=pcall(E.VolleyLock.Evaluate,F.source,F.world,mE,F.at,nil,E.Teams.GetActorTeamName(JE));if not EE then F.volleyScanFailed=true;end;aE=if EE then if type(QE)=="table"then if j(QE.ApproachSeconds)and QE.ApproachSeconds>=0 then if QE.ApproachSeconds<(aE or math.huge)then QE.ApproachSeconds else aE else aE else aE else aE;else end;else end;else end;else end;end;-- Native Evaluate is a forecast, not an acquired Volley claim. A fresh
-- negative scan must retire the prior forecast even if the ball is unchanged.
local previous=Q.lockThreat;
if aE then
 Q.lockThreat={flightKey=F.flightKey,ballId=F.ballId,world=F.world,trajectory=F.sourceTrajectory,endsAt=F.at+aE};
else
 if previous then Q.expiredLockThreats=(Q.expiredLockThreats or 0)+1;end;
 Q.lockThreat=nil;
end;
F.lockTime=aE;return aE;end;local function F(aE,mE,JE)
local EE=math.min(J.PredictionHorizon,JE[#JE].t);
if aE.receiverContextMissing then return nil;end;
if aE.receiverChecked and(aE.receiverTime~=nil or(aE.receiverHorizon or 0)>=EE)then
 return aE.receiverTime and aE.receiverTime<EE and aE.receiverTime or nil;
end;
aE.receiverChecked=true;aE.receiverHorizon=EE;
aE.receiverTime=nil;aE.receiverCharacter=nil;aE.receiverActor=nil;aE.receiverScanFailed=nil;
if EE<=0 then return nil;elseif E.Motion.GetContext(aE.character)==nil then aE.receiverContextMissing=true;return nil;end;local QE,GE={};local function UE(NE,gE)if NE then if NE==aE.character then return;elseif QE[NE]then return;end;else return;end;QE[NE]=true;local QE,zE=pcall(cE,aE,NE,gE,JE,GE and math.min(EE,GE)or EE);
if QE then if zE then GE=zE;aE.receiverCharacter=NE;aE.receiverActor=gE;end;
else aE.receiverScanFailed=true;end;end;local function cE(JE)if not(JE)then return;end;for EE,EE in JE:GetChildren()do if EE:IsA("Model")then UE(EE);end;end;end;for JE,JE in a[8]:GetPlayers()do UE(JE.Character,JE);end;mE=a[6]:FindFirstChild("Characters");cE(mE);cE(mE and mE:FindFirstChild("Players"));cE(mE and mE:FindFirstChild("NPCs"));aE.receiverChecked=true;aE.receiverTime=GE;return GE;end;-- A nearby trajectory or an expanded goal-margin crossing is not a goal.
-- Keep passive catches and already-settled loose-ball collection; only a real
-- native defended-goal crossing authorizes an airborne-ball Dive/Jump by
-- default. The legacy miss option remains a deliberate, explicit opt-in.
local function keeperFlightActionAllowed(frame,plan)
 if plan and plan.kind=='HOLD'then return true end
 if frame and frame.state and frame.state.Mode=='Resting'and frame.loose then return true end
 if frame and frame.goalPosition~=nil and not frame.miss and j(frame.eta)and frame.eta>0 then return true end
 if a[5].KeeperReactToMisses==true and frame and frame.miss and frame.goalPosition~=nil and j(frame.eta)and frame.eta>0 then return true end
 Q.nonGoalFlightActionsRejected=(Q.nonGoalFlightActionsRejected or 0)+1
 Q.lastFlightActionRejection='free ball has no native defended-goal crossing'
 return false
end
local keeperPassInterceptionEnabled=false;local keeperReceiverTime=F;local function aE(cE,mE,JE)if not keeperFlightActionAllowed(cE,mE)then return false end;if cE.flickControlUntil then if cE.at<cE.flickControlUntil then if cE.eta>J.UrgentShotSeconds then if mE.contact.time>J.FlickContactLimit then return false;end;end;end;end;if cE.pass and(not cE.state or cE.state.Mode~="Resting")and(cE.goalPosition==nil or cE.miss)and mE.kind~="HOLD"and not keeperPassInterceptionEnabled then
 Q.disabledPassInterceptions=(Q.disabledPassInterceptions or 0)+1;return false;
end;
local EE,QE=F(cE,mE,JE),(cE.intercept or cE.loose or cE.pass or cE.flick)and J.WaitContactOrderMarginSeconds or-J.WaitContactOrderMarginSeconds;
if cE.pass and(not cE.state or cE.state.Mode~="Resting")and(cE.goalPosition==nil or cE.miss)and(cE.receiverContextMissing or cE.receiverScanFailed)then
 Q.uncertainPassRejects=(Q.uncertainPassRejects or 0)+1;return false;
end;if EE then if EE<=mE.contact.time+QE then return false;end;end;QE,JE=pcall(N,cE);
if cE.pass and(not cE.state or cE.state.Mode~="Resting")and(cE.goalPosition==nil or cE.miss)and(not QE or cE.volleyScanUnavailable or cE.volleyScanFailed)then
 Q.uncertainPassRejects=(Q.uncertainPassRejects or 0)+1;return false;
end;
if QE then if JE then if JE<=mE.contact.time+J.LockContactMarginSeconds then return false;end;end;end;if cE.intercept and(mE.kind=="DIVE"or mE.kind=="JUMP_DIVE")then if mE.contact.time-mE.delay>J.CatchWindowSeconds then return false;end;end;if cE.intercept or cE.loose then if mE.contact.clearance<J.InterceptMinimumClearance then return false;end;if mE.kind=="JUMP"or mE.kind=="JUMP_DIVE"then if mE.contact.time>J.WaitForecastSeconds then return false;end;end;EE,QE=E.Physics.GetStateAtTime(cE.state,cE.at+mE.contact.time,cE.world,{}),Z(cE.context);if EE.Velocity:Dot(cE.context.forward)>2 then return false;elseif(EE.Position-cE.context.goal.Position):Dot(cE.context.forward)<r(cE.context,cE.context.forward)then return false;elseif QE then if not(P(QE,EE.Position))then return false;end;end;end;return true;end;local function cE(mE,JE,EE)table.sort(mE,vE);for QE,QE in mE,nil,nil do if aE(JE,QE,EE)then return QE;end;end;return nil;end;local function mE(JE,EE)return EE and EE.character==JE.character and EE.root==JE.root and EE.ballId==JE.ballId and EE.flightKey==JE.flightKey and EE.world==JE.world and EE.goal==JE.context.goal and EE.team==JE.context.team and h(EE.trajectory,JE.sourceTrajectory);end;local function JE(EE,QE,GE)if not(mE(EE,Q.keeperWait))then Q.keeperWait=nil;end;if not QE or QE.kind~="DIVE"then return QE;elseif QE.delay~=0 then return QE;end;local mE,UE=J.WaitLaunchReserveSeconds,math.max(EE.readClock,os.clock());if EE.eta<=J.WaitUrgentGoalSeconds then return QE;elseif QE.contact.time<=mE then return QE;elseif Q.keeperWait then if UE>=Q.keeperWait.deadline-J.WaitMinimumSeconds then return QE;end;end;local NE=F(EE,QE,GE);if(EE.intercept or EE.loose)and QE.contact.time>J.WaitForecastSeconds then elseif QE.contact.time>J.LateCommitSeconds then elseif NE then if NE>=QE.contact.time-J.WaitContactOrderMarginSeconds then return QE;end;else return QE;end;local gE=math.min(0.12,QE.contact.clearance);local function zE(jE)local WE=dE(EE,"DIVE",jE,QE.name,GE);if WE then if WE.contact.clearance>=gE then if aE(EE,WE,GE)then return WE;end;end;end;return nil;end;NE=Q.keeperWait;if NE then local GE=NE.deadline-EE.readClock;local gE=GE>J.WaitMinimumSeconds and GE>UE-EE.readClock and zE(GE);if gE then return gE;end;end;local GE,gE;for jE=#m,1,-1 do if m[jE]<EE.eta-J.GoalMarginSeconds-mE then GE=zE(m[jE]);if GE then gE=jE;break;end;else end;end;if not(GE)then return QE;end;local jE=GE.delay-mE;jE=if NE then math.min(jE,NE.deadline-EE.readClock)else jE;if jE<=J.WaitMinimumSeconds then return QE;elseif jE<=UE-EE.readClock then return QE;end;NE=zE(jE);if NE then else for mE=gE-1,1,-1 do if m[mE]<=jE+1.0E-6 then NE=zE(m[mE]);if NE then break;end;else end;end;end;if NE then if NE.delay<=J.WaitMinimumSeconds then return QE;elseif NE.delay<=UE-EE.readClock then return QE;end;else return QE;end;UE=EE.readClock+NE.delay;if UE<=os.clock()+J.WaitMinimumSeconds then return QE;end;if Q.keeperWait then Q.keeperWait.deadline=math.min(Q.keeperWait.deadline,UE);else Q.keeperWait={character=EE.character,root=EE.root,ballId=EE.ballId,flightKey=EE.flightKey,world=EE.world,goal=EE.context.goal,team=EE.context.team,trajectory=EE.sourceTrajectory,deadline=UE};end;return NE;end;local function m(mE,EE,QE)local GE,UE=pcall(JE,mE,EE,QE);if GE then return UE;end;return EE;end;local function mE(JE,EE)local QE,GE={kind="HOLD",delay=0};if Q.ownedMove then GE=table.clone(JE);GE.movementVelocity=Vector3.zero;else GE=JE;end;JE=YE(GE,QE,EE,true);if not JE then return nil;end;QE.contact=JE;QE.score=L(QE,JE);return QE;end;local function JE(EE,QE)local GE=math.max(EE:Dot(QE),0);return(EE-QE*GE).Magnitude<=J.ClaimSideReach+GE*J.ClaimYawReach;end;local function EE(QE)local GE=KE(QE,J.PredictionHorizon);local UE=mE(QE,GE);if UE and UE.contact.time<=J.ClaimHoldSeconds then return UE;elseif os.clock()<Q.nextActionAt then return UE;end;local NE,gE=QE.context,QE.rootCF.Position;local zE,jE,WE,pE,HE,yE=U(QE.state.Position-gE),U(QE.settle-gE),r(NE,NE.forward),Z(NE),{},x[a[5].KeeperDiveFilter]or(a[5].KeeperBackRecovery and not QE.ownThrow and v or d);for d,v in yE,nil,nil do d=E.Dive.GetDirectionChoiceByName(v);local x=(NE.forward*d.Forward+NE.right*d.Right).Unit;if JE(zE,x)or JE(jE,x)then d=E.Dash.GetBoundaryClearedTravel(QE.root,x,QE.diveDistance or E.Dive.Constants.Distance,QE.rootCF);local JE=gE+x*d;if(JE-NE.goal.Position):Dot(NE.forward)>=WE and(if pE then P(pE,JE)else not pE)then local x=dE(QE,"DIVE",0,v,GE,nil);if x then if U(fE(QE,x,x.contact.time).Position-gE).Magnitude<=d+0.5 then table.insert(HE,x);end;end;end;end;end;return cE(HE,QE,GE)or UE;end;local function d(v,x)if x.kind~="DIVE"then local JE=E.Hitboxes.GoalkeeperAirReceive;local QE=E.Physics.GetStateAtTime(v.state,v.at+x.contact.time,v.world,{}).Position.Y-(v.rootCF.Position.Y+JE.CFrameOffset.Y+JE.Size.Y*0.5);JE=if QE>0 then if v.gravity>0 then(v.jumpSpeed-math.sqrt(math.max(0,v.jumpSpeed^2-2*v.gravity*QE)))/v.gravity else 0 else 0;if x.contact.time<=math.max(v.legitCommit,J.LegitJumpLead,x.queueDelay+JE+J.LegitTravelMargin)then return x;end;return nil;end;local JE=(E.Physics.GetStateAtTime(v.state,v.at+x.contact.time,v.world,{}).Position-x.origin.Position):Dot(e(x));local e=E.Dive.GetCurveSecondsForTravel(math.max(JE-J.LegitReachSlack,0),v.diveDistance or E.Dive.Constants.Distance);if x.contact.time<=math.max(v.legitCommit,e+J.LegitTravelMargin)then return x;end;return nil;end;local function v(x,e)if not keeperFlightActionAllowed(x)then return nil end;if a[5].KeeperTryEveryShot or x.miss or x.legit then if x.intercept then return nil;elseif x.loose then return nil;elseif x.eta>J.TryDiveSeconds then return nil;end;else return nil;end;local JE;for QE,QE in _E(x)do local GE,UE=SE(x,"DIVE",0,QE),x.immediate and x.immediate[QE];UE=if UE==nil then(YE(x,GE,e,true))else UE;if UE and UE.time~=nil then if JE then if UE.miss<JE.contact.miss then GE.contact=UE;GE.try=true;JE=GE;else end;else GE.contact=UE;GE.try=true;JE=GE;end;else end;end;if not(JE)then return nil;end;local QE=F(x,JE,e);if QE then if QE<x.eta then return nil;end;end;e,QE=pcall(N,x);if e then if QE then if QE<x.eta then return nil;end;end;end;return JE;end;local function x(F,e,JE)local QE,GE={},a[5].KeeperHighBallJumps and not Q.jump and F.landed and os.clock()>=Q.nextJumpAt and F.jumpSpeed>0;if GE then local UE,NE={kind="JUMP",delay=0,queueDelay=Q.queueEstimate};if F.legit then if Q.ownedMove then local gE=table.clone(F);gE.movementVelocity=Vector3.zero;NE=gE;else NE=F;end;else NE=F;end;local gE=YE(NE,UE,e,true);if gE then UE.contact=gE;UE.score=L(UE,gE);table.insert(QE,UE);end;end;if not(sE(F,e,JE))then return cE(QE,F,e);end;local L=_E(F);local sE,UE=pcall(RE,F,L,e);L=if sE then UE else L;for RE,RE in L,nil,nil do sE=dE(F,"DIVE",0,RE,e,nil);if sE then table.insert(QE,sE);end;end;if#QE>0 then if F.legit then table.sort(QE,vE);for vE,vE in QE,nil,nil do if aE(F,vE,e)then F.legitHold=true;if d(F,vE)then return vE;end;if vE.kind=="DIVE"then break;end;end;end;if F.legitHold then return nil;end;else UE=cE(QE,F,e);if UE then return m(F,UE,e);end;end;local d,vE=pcall(N,F);if d then if vE then return nil;end;end;table.clear(QE);end;if F.intercept then return nil;end;local d={};local function N(vE,sE,RE)if sE>=JE-0.005 then return;end;local JE=SE(F,vE,sE,RE);sE=YE(F,JE,e,false);if sE then JE.rawMiss=sE.miss;JE.rawContact=sE;table.insert(d,JE);end;end;for vE,vE in L,nil,nil do for L,L in R,nil,nil do N("DIVE",L,vE);end;if GE and a[5].KeeperJumpThenDive and not F.legit then for R,R in c,nil,nil do N("JUMP_DIVE",Q.queueEstimate+R,vE);end;end;end;table.sort(d,xE);for R,c in d,nil,nil do if R>J.MaxFinalCandidates then break;end;R=dE(F,c.kind,c.delay,c.name,e,c);if R then table.insert(QE,R);end;end;return cE(QE,F,e);end;-- The reserve limits future prediction. It must not discard a save whose native
-- contact exists now, before a verified goal crossing. No enlarged hitbox or
-- future approach is accepted by this path.
local function keeperImmediateContact(frame,plan)
 if plan.kind~='DIVE'or plan.delay~=0 or not frame.goalPosition or frame.miss
  or not j(frame.eta)or frame.eta<=0 or frame.eta>J.GoalMarginSeconds+.0001 then return nil end
 local direction=e(plan)
 local hit=E.Contacts.FindDiveSaveContact(a[3],frame.state.Position,frame.state.Position,
  {BallRadius=frame.radius,DiveDirection=direction,StartRootCFrame=frame.rootCF,EndRootCFrame=frame.rootCF})
 if not hit or not j(hit.Alpha)or hit.Alpha<0 or hit.Alpha>1e-6 then return nil end
 local delta=frame.state.Position-frame.rootCF.Position
 if delta.Magnitude>.001 then
  local ignore={frame.character};local ball=E.Renderer.GetBall()
  if ball then ignore[#ignore+1]=ball end
  z.FilterDescendantsInstances=ignore;z.CollisionGroup=frame.root.CollisionGroup
  if a[6]:Raycast(frame.rootCF.Position,delta,z)then return nil end
 end
 return{time=0,closest=0,miss=0,clearance=0}
end
local function keeperImmediatePlan(frame)
 if not frame.goalPosition or frame.miss or not j(frame.eta)or frame.eta<=0
  or frame.eta>J.GoalMarginSeconds+.0001 then return nil end
 for _,name in _E(frame)do
  local plan=SE(frame,'DIVE',0,name)
  local contact=keeperImmediateContact(frame,plan)
  if contact then
   plan.contact=contact;plan.currentContact=true
   Q.currentContactPlans=(Q.currentContactPlans or 0)+1
   return plan
  end
 end
 return nil
end

local function d(R)local immediate=keeperImmediatePlan(R);if immediate then return immediate;end;local c=math.min(J.PredictionHorizon,R.eta-J.GoalMarginSeconds);if c<=1.0E-4 then return nil;end;local N=KE(R,c);local L=mE(R,N);if L then return L;end;if Q.jump then if not(a[5].KeeperJumpThenDive)then return nil;end;end;R.legitHold=nil;L=x(R,N,c);if L then return L;elseif R.legitHold then return L;end;if R.legit then if R.miss then if R.legitCommit==0 then return nil;end;end;end;return v(R,N);end;local function v(x,R)if not keeperFlightActionAllowed(x,R)then return false end;local c=a[5].KeeperHighBallJumps;local N=if c then R.kind=="JUMP_DIVE"and not a[5].KeeperJumpThenDive else not c;if N then return false;elseif C(x.character,x.humanoid)then if y()then return false;end;else return false;end;if Q.ownedMove then o(true);Q.nextPlanAt=0;return false;end;N=k(x.character,x.root,x.humanoid);if N then if not(h(x.sourceTrajectory,N.sourceTrajectory))then Q.lastFrame=nil;Q.nextPlanAt=0;return false;end;end;if if N then not N.eta else not N then return false;elseif N.eta<=0 then return false;elseif N.flightKey~=x.flightKey or N.ballId~=x.ballId or N.world~=x.world then return false;elseif N.context.goal~=x.context.goal then return false;elseif N.context.team~=x.context.team then return false;elseif N.landed then if N.jumpSpeed<=0 then return false;elseif Q.jump then return false;elseif os.clock()<Q.nextJumpAt then return false;end;else return false;end;x=nil;if R.kind=="JUMP_DIVE"then if not(table.find(_E(N),R.name))then return false;end;x=SE(N,"JUMP_DIVE",R.delay,R.name);if R.useAssist then x.assist=t(N,x);end;else x={kind="JUMP",delay=0,queueDelay=Q.queueEstimate};end;R=math.min(J.PredictionHorizon,N.eta-J.GoalMarginSeconds);if R<=1.0E-4 then return false;end;c=KE(N,R);x.contact=YE(N,x,c,true);if x.contact then if not(aE(N,x,c))then return false;end;else return false;end;c=E.Controllers.CreateNativeJumpImpulseReader(N.character);if C(N.character,N.humanoid)then if V(N.character,N.root)then return false;elseif y()then return false;elseif Q.jump then return false;elseif os.clock()<Q.nextJumpAt then return false;elseif not(E.Controllers.IsLanded(N.character,N.humanoid))then return false;end;else return false;end;if not keeperFlightActionAllowed(N,x)or not keeperFinalFlightCurrent(N)then return false;end;local R,L=pcall(E.Movement.Jump);Q.nextJumpAt=os.clock()+J.JumpRetrySeconds;if if R then not L else not R then if not(y())then pcall(E.Movement.ReleaseJump);end;return false;end;Q.jump={phase="QUEUED",requested=os.clock(),reader=c,character=N.character,root=N.root,initialY=N.root.Position.Y,flightKey=N.flightKey,latch=true,planned=x.kind,validationFrame=N};Q.pending=nil;return true;end;local function x(R,c,N)local L=Q.jump;if not(L)then return false;end;if L.character~=R or not c.Parent then M();Q.jump=nil;return false;end;if L.phase=="QUEUED"then local F=if L.reader then L.reader()else c.AssemblyLinearVelocity.Y>1 and c.Position.Y>L.initialY+0.035 and not E.Controllers.IsLanded(R,N);if F then L.phase,L.launched="AIRBORNE",os.clock();Q.queueEstimate=Q.queueEstimate*0.7+math.clamp(L.launched-L.requested,0.015,0.2)*0.3;M();elseif L.reader and F==nil then u();elseif os.clock()-L.requested>J.JumpQueueTimeout then u();end;return true;end;if E.Controllers.IsLanded(R,N)then M();Q.jump=nil;end;return false;end;local function R(c)if not(C(c.character,c.humanoid))then return;end;Q.allowPositioning=false;if Q.ownedMove then local N=o(true);Q.lastFrame=nil;Q.nextPlanAt=0;if N then return;end;end;local N=k(c.character,c.root,c.humanoid);if(if N then not N.eta else not N)or N.eta<=0 or N.flightKey~=c.flightKey or N.root~=c.root or N.context.goal~=c.context.goal then Q.lastFrame=nil;Q.nextPlanAt=0;return;end;if C(N.character,N.humanoid)then if V(N.character,N.root)then return;end;else return;end;c=math.min(J.PredictionHorizon,N.eta-J.GoalMarginSeconds);if c<=1.0E-4 or not YE(N,{kind="HOLD",delay=0},KE(N,c),true)then Q.lastFrame=nil;Q.nextPlanAt=0;return;end;N.plannerAnchor=os.clock();Q.lastFrame=N;Q.nextPlanAt=math.min(Q.nextPlanAt,A(N));end;local function c(N)local L=Q.jump;if L then if L.phase~="QUEUED"then return false;end;else return false;end;local F=a[5].KeeperHighBallJumps;local e=if F then L.planned=="JUMP_DIVE"and not a[5].KeeperJumpThenDive else not F;return e or S:GetFocusedTextBox()~=nil or os.clock()<Q.manualActionUntil or N~=nil and(N.phase~="MOVEMENT"or L.flightKey~=N.flightKey
 or L.validationFrame~=nil and(N.world~=L.validationFrame.world or l(L.validationFrame,N)));end;local function N(L)local F;if L.reader then F=L.reader();else local e=L.character and L.character:FindFirstChildOfClass("Humanoid");F=L.root and L.root.Parent and e and j(L.initialY)and L.root.AssemblyLinearVelocity.Y>1 and L.root.Position.Y>L.initialY+0.035 and not E.Controllers.IsLanded(L.character,e);end;if Q.jump~=L then return;end;if F then L.phase,L.launched="AIRBORNE",os.clock();else u();end;end;local function L(F)pcall(i,F);if Q.jump then if Q.jump.phase=="QUEUED"then pcall(N,Q.jump);end;end;pcall(M);if Q.jump then if Q.jump.phase~="QUEUED"then if not(Q.jump.latch)then Q.jump=nil;end;end;end;B(true);T();if Q.jumpBlockOwned then Q.jumpBlockOwned=not pcall(E.Movement.SetJumpStateBlocked,"GoalkeeperSave.Queue",false);end;Q.currentContext=nil;Q.pending=nil;Q.wasKeeper=false;end;local function N()return Q.wasKeeper or Q.motionLease~=nil or Q.jump~=nil or Q.ownedMove~=nil or Q.recovery~=nil or Q.jumpBlockOwned;end;local function T(F,e,dE,vE)local xE=E.Controllers.GetMoveCommand(F);if not(W(xE))then return true,false;end;local sE=false;a[1].keeperDiving=true;local RE,cE=pcall(function()sE=true;E.Controllers.SetMoveCommand(F,e.direction);if E.Dive.GetDirectionChoice(E.Controllers.GetMoveCommand(F),dE,vE).Name~=e.choice.Name then return false;end;return E.Role.Dive();end);a[1].keeperDiving=false;if not(pcall(function()if sE then if a[3].Character~=F then return;elseif not(F.Parent)then return;end;else return;end;local dE=E.Controllers.GetMoveCommand(F);assert(W(dE));if dE.Magnitude>0.01 then if dE.Unit:Dot(e.direction)>0.999 then E.Controllers.SetMoveCommand(F,xE);end;end;end))then Q.failed=true;end;return RE,cE==true;end;local function F(e,dE)if not keeperFlightActionAllowed(e,dE)then return false end;if C(e.character,e.humanoid)then if dE.kind~="DIVE"then return false;elseif dE.delay~=0 then return false;elseif Q.jump then return false;elseif os.clock()-e.readClock>0.09 then return false;elseif V(e.character,e.root)then return false;elseif os.clock()<Q.nextActionAt then return false;elseif not(E.Role.IsGoalkeeper())then return false;end;else return false;end;o(true);local vE=k(e.character,e.root,e.humanoid);if vE then if not(h(e.sourceTrajectory,vE.sourceTrajectory))then Q.lastFrame=nil;Q.nextPlanAt=0;return false;end;end;if vE then if vE.legit then if vE.eta then if vE.flightKey~=e.flightKey or vE.ballId~=e.ballId or vE.world~=e.world then return false;elseif vE.context.goal~=e.context.goal then return false;elseif vE.context.team~=e.context.team then return false;elseif not(table.find(_E(vE),dE.name))then return false;end;else return false;end;else return false;end;else return false;end;local current=dE.currentContact==true;e=SE(vE,"DIVE",0,dE.name);
local sE;
if current then e.contact=keeperImmediateContact(vE,e);sE={{t=0,p=vE.state.Position}};
else e.assist=t(vE,e);local xE=math.min(E.Dive.Constants.SaveWindowSeconds,vE.eta-J.GoalMarginSeconds);if xE<=1.0E-4 then return false;end;sE=KE(vE,xE);e.contact=YE(vE,e,sE,true);end;
if e.contact then if not current and not(aE(vE,e,sE))then Q.rejectedReceiverOrder=(Q.rejectedReceiverOrder or 0)+1;return false;end;else return false;end;if not keeperFlightActionAllowed(vE,e)or not keeperFinalFlightCurrent(vE)then return false;end;dE,sE=T(vE.character,e,vE.cameraCF,vE.look);if not dE then pcall(E.Role.Cleanup);error("dive");end;if not sE then return false;end;Q.nextActionAt=math.max(Q.nextActionAt,os.clock()+keeperRepeatSeconds());Q.nextPlanAt=0;Q.allowPositioning=false;Q.pending=nil;return true;end;local function e(dE,vE)if not keeperFlightActionAllowed(dE,vE)then return false end;if dE.legit then return F(dE,vE);end;local F=C(dE.character,dE.humanoid);local xE=(if F then vE.kind~="DIVE"else not F)or vE.delay~=0 or Q.jump and not a[5].KeeperJumpThenDive;if xE or os.clock()-dE.readClock>0.09 or Q.jump and(Q.jump.phase~="AIRBORNE"or os.clock()-Q.jump.launched<J.JumpDiveMinimumAge)then return false;elseif V(dE.character,dE.root)then return false;elseif os.clock()<Q.nextActionAt then return false;end;o(true);local sE=k(dE.character,dE.root,dE.humanoid);if sE and not h(dE.sourceTrajectory,sE.sourceTrajectory)then Q.lastFrame=nil;Q.nextPlanAt=0;return false;end;if not sE or not sE.eta then return false;elseif sE.flightKey~=dE.flightKey or sE.ballId~=dE.ballId or sE.world~=dE.world then return false;elseif sE.context.goal~=dE.context.goal then return false;elseif sE.context.team~=dE.context.team then return false;end;if not(table.find(_E(sE),vE.name))then return false;end;local current=vE.currentContact==true;local _E=SE(sE,"DIVE",0,vE.name);if not current and vE.useAssist then _E.assist=t(sE,_E);elseif vE.try then _E.assist=t(sE,_E);end;if current then F=keeperImmediateContact(sE,_E);xE={{t=0,p=sE.state.Position}};
else F=math.min(E.Dive.Constants.SaveWindowSeconds,sE.eta-J.GoalMarginSeconds);if F<=1.0E-4 then return false;end;xE=KE(sE,F);F=YE(sE,_E,xE,true);if F then else if _E.assist then _E.assist=nil;F=YE(sE,_E,xE,true);else end;end;end;
if not F then return false;end;_E.contact=F;if not current and not(aE(sE,_E,xE))then Q.rejectedReceiverOrder=(Q.rejectedReceiverOrder or 0)+1;return false;end;dE=(current or sE.loose or vE.try)and _E or m(sE,_E,xE);if dE.delay>0 then Q.lastFrame=sE;D(sE,dE);Q.nextPlanAt=A(sE);Q.allowPositioning=true;return false;end;if os.clock()-sE.readClock>0.09 then Q.nextPlanAt=0;return false;end;xE,dE={sE.character},E.Renderer.GetBall();if dE then table.insert(xE,dE);end;z.FilterDescendantsInstances=xE;z.CollisionGroup=sE.root.CollisionGroup;dE=fE(sE,_E,F.closest).Position-sE.root.Position;if dE.Magnitude>0.05 and a[6]:Raycast(sE.root.Position,dE,z)then return false;elseif C(sE.character,sE.humanoid)then if Q.motionLease then return false;elseif Q.jump then if not(a[5].KeeperJumpThenDive)then return false;end;end;else return false;end;if not keeperFlightActionAllowed(sE,_E)or not keeperFinalFlightCurrent(sE)then return false;end;Q.leaseId=Q.leaseId+1;local m={};m.character=sE.character;m.root=sE.root;m.lockName="GoalkeeperSave."..Q.leaseId;m.lockHeld=false;m.closed=false;m.deadline=os.clock()+E.Dive.Constants.DurationSeconds+2;m.diveAt=os.clock();m.ballId=sE.ballId;local previousActionAt=Q.nextActionAt;Q.motionLease=m;Q.nextActionAt=os.clock()+keeperRepeatSeconds();local t,aE;local KE=false;local function SE()return _E.basis;end;local function YE(vE,vE)if Q.motionLease==m then if m.controller then if m.controller==vE then B(false,m);end;else B(false,m);end;end;end;if setstackhidden then setstackhidden(SE,true);setstackhidden(YE,true);end;dE=pcall(function()m.lockHeld=true;E.Movement.LockMovement(m.lockName);t=E.Dive.Run(sE.root,sE.humanoid,_E.choice,SE,{Assist=_E.assist,StartedAt=sE.at,Finish=YE});assert(t and Q.motionLease==m and not m.closed);local SE=t;m.controller,Q.controller=SE,SE;assert(C(sE.character,sE.humanoid));SE=E.Actions.GoalkeeperDive({AimDirection=_E.direction,DirectionName=_E.name,DiveMotion=assert(E.Dive.GetMotionSample(sE.root)),ShotTime=sE.at});aE={command=SE,ballId=sE.ballId,lease=m};Q.pending=aE;local YE,vE=pcall(E.Protocol.Send,SE);if YE then if j(vE)then if SE.ActionId~=vE then KE=true;error("send");end;else KE=true;error("send");end;else KE=true;error("send");end;aE.id=vE;if Q.motionLease==m then if not(m.closed)then pcall(E.Presentation.Play,sE.character,_E.name,sE.at);end;end;end);if not dE then Q.nextActionAt=math.max(previousActionAt,os.clock()+J.RuntimeErrorRetrySeconds);Q.localDiveStartFailures=(Q.localDiveStartFailures or 0)+1;end;if not dE then F=m.controller~=nil;B(true,m);if t and not F then pcall(t.Cancel);end;if Q.pending==aE then Q.pending=nil;end;if KE then Q.failed=true;L(true);end;return false;end;q(m.diveAt);M();Q.jump=nil;return true;end;-- A transient positioning query must not disable coverage for the session.
-- This backoff applies only after an error; normal coverage has no new delay.
local function keeperCoverageReady()
 if not Q.coverageFailed then return true end
 if os.clock()<(Q.coverageRetryAt or 0)then return false end
 Q.coverageFailed=nil;Q.coverageFrame=nil;Q.passCoverFrame=nil;Q.passCoverKey=nil
 Q.coverageNextAt=0;Q.passCoverNextAt=0
 Q.coverageRecoveries=(Q.coverageRecoveries or 0)+1
 return true
end
local function keeperCoverageError(reason)
 Q.coverageFailed=true;Q.coverageRetryAt=os.clock()+1
 Q.coverageErrors=(Q.coverageErrors or 0)+1;Q.lastCoverageError=tostring(reason):sub(1,350)
 Q.coverageFrame=nil;Q.passCoverFrame=nil;Q.passCoverKey=nil;Q.allowPositioning=false
 o(true)
end
-- Walking only. Sample the native flight at the keeper's defensive depth;
-- the save planner remains the only authority for Dive/Jump/contact.
local function keeperFlightWalkTarget(frame,remaining,depth)
 if not frame.goalPosition or frame.miss or not j(remaining)or remaining<=0 then return nil end
 local cached=frame.walkFlightTarget
 if cached and cached.depth==depth and os.clock()-cached.at<1/J.CoverageUpdateHz then return cached.point end
 local elapsed=math.max(0,os.clock()-frame.readClock)
 local context=frame.context
 local function at(seconds)
  local ok,state=pcall(E.Physics.GetStateAtTime,frame.state,frame.at+elapsed+seconds,frame.world,{})
  if not ok then Q.walkFlightReadErrors=(Q.walkFlightReadErrors or 0)+1;return nil end
  return type(state)=='table'and W(state.Position)and state.Position or nil
 end
 local position=at(0)
 if not position then return nil end
 local point=frame.goalPosition
 local previous=(position-context.goal.Position):Dot(context.forward)-depth
 if previous>0 then
  local horizon=math.min(remaining,J.PredictionHorizon)
  local left=0
  for index=1,8 do
   local right=horizon*index/8
   local sample=at(right)
   if not sample then return nil end
   local current=(sample-context.goal.Position):Dot(context.forward)-depth
   if current<=0 then
    -- Re-evaluate the native curve, not a straight line to the goal endpoint.
    for _=1,5 do
     local middle=(left+right)*.5
     local refined=at(middle)
     if not refined then return nil end
     if(refined-context.goal.Position):Dot(context.forward)>depth then left=middle
     else right=middle;sample=refined end
    end
    point=sample;break
   end
   left=right
  end
 else
  -- The ball has already passed the walking depth: retreat towards its real
  -- crossing instead of walking farther upfield behind it.
  depth=math.max(0,math.min(depth,(position-context.goal.Position):Dot(context.forward)))
 end
 local half=math.max(.5,r(context)-math.max(1.5,frame.radius or 0))
 local result=context.goal.Position+context.forward*depth
  +context.right*math.clamp((point-context.goal.Position):Dot(context.right),-half,half)
 frame.walkFlightTarget={depth=depth,at=os.clock(),point=result}
 return result
end

local function m(q,M)if not Q.focused or S:GetFocusedTextBox()then o(true);return;end;if not q.isCoverage and q.sourceTrajectory and not keeperFinalFlightCurrent(q)then o(true);return;end;if Q.allowPositioning then if not(a[5].KeeperAutoPosition)then o(true);return;end;else o(true);return;end;if Q.jump then o(false);return;elseif Q.controller then o(false);return;end;if a[5].KeeperManualFirst then if H()then Q.manualUntil=os.clock()+J.ManualReleaseGrace;o(false);return;end;end;if os.clock()<Q.manualUntil or os.clock()-q.readClock>=J.CachedFrameMaxAge then o(true);return;end;if V(q.character,q.root)or not E.Controllers.IsLanded(q.character,q.humanoid)then o(false);return;end;local F=q.eta and q.eta-math.max(0,os.clock()-q.readClock)or nil;local t,aE,KE=F~=nil and F>0 and q.goalPosition~=nil,q.isCoverage==true,a[5].KeeperStyle=="Legit";local SE=KE and"Legit"or a[5].KeeperPositionMode;if KE then if t then if q.pass or q.flick then o(true);return;elseif not(q.legitCommit and q.legitCommit>0)then o(true);return;end;end;else local _E=aE and(not keeperCoverageReady() or not(a[5].KeeperPreShotCoverage or q.rushOut or q.isBallCoverage and a[5].KeeperTrackBall==true));if _E or(if aE then not aE else not t)and SE=="Incoming Shots"then o(true);return;elseif q.eta then if not(t)then if not(q.loose)then o(true);return;end;end;end;end;local _E=q.context;local YE,dE,vE=_E.goal.Position,J.HomeDepth;if KE then local xE=0;if t then if q.miss then else local sE,RE,cE=math.max(0.5,r(_E)-2),q.state.Position-YE,q.goalPosition-YE;local mE,JE=RE:Dot(_E.forward),cE:Dot(_E.forward);local QE=mE-JE>0.001 and math.clamp((mE-dE)/(mE-JE),0,1)or 1;xE=math.clamp(RE:Lerp(cE,QE):Dot(_E.right),-sE,sE);end;else end;vE=q.isPassCoverage and q.coverageTarget or YE+_E.forward*dE+_E.right*xE;else local xE,sE=q.state.Position-YE,math.max(0.5,r(_E)-2);local RE=xE:Dot(_E.right)*dE/math.max(dE,xE:Dot(_E.forward));if t then xE=(q.goalPosition-YE):Dot(_E.right);RE=math.clamp((q.root.Position-YE):Dot(_E.right),xE-J.SafeLateralReach,xE+J.SafeLateralReach);dE=if q.state.Position.Y-q.root.Position.Y>5 then math.max(3.5,dE-2.5)else dE;else end;RE=math.clamp(RE,-sE,sE);vE=aE and q.coverageTarget or YE+_E.forward*dE+_E.right*RE;end;if t and not q.miss then local nativeTarget=keeperFlightWalkTarget(q,F,dE);if nativeTarget then vE=nativeTarget;Q.lastPositionReason='native flight at defensive depth';end;end;if Q.positionGoal~=_E.goal or Q.positionCoverage~=aE or Q.positionFlight~=q.flightKey or Q.positionMode~=SE then _();Q.positionGoal=_E.goal;Q.positionCoverage=aE;Q.positionFlight=q.flightKey;Q.positionMode=SE;Q.positionTarget=vE;elseif U(vE-Q.positionTarget).Magnitude>J.TargetChangeDeadzone then dE=t and F<0.35 and 1 or 1-math.exp(-math.clamp(M,0,0.1)/J.TargetResponseSeconds);Q.positionTarget=Q.positionTarget:Lerp(vE,dE);end;KE,YE,SE=U(Q.positionTarget-q.root.Position),aE and J.CoverageStartRadius or(t and J.PositionStartDeadzone or J.HomeRadius),aE and J.CoverageStopRadius or(t and J.PositionDeadzone or J.HomeStopRadius);YE=math.max(YE,SE+0.05);dE=KE.Magnitude;if Q.positionActive then if dE<=(aE and SE+math.min(0.15,(YE-SE)*0.5)or SE)then o(true);return;end;elseif dE<YE then if Q.ownedMove then o(true);end;return;else Q.positionActive=true;end;local _,vE=KE:Dot(_E.forward),KE:Dot(_E.right);YE=if if aE then not aE else if t then F>1.3 else not t then if math.abs(_)>1.4 then _E.forward*_+_E.right*vE*0.2 else if math.abs(vE)>SE then _E.right*vE else _E.forward*_ else if aE then KE else if F>0.65 then _E.forward*_*0.6+_E.right*vE else KE;if YE.Magnitude<0.05 then o(true);return;end;F,_=YE.Unit*math.clamp((dE-SE)/3,0,1),Q.ownedMove;F=if t and q.eta and q.eta-math.max(0,os.clock()-q.readClock)<J.UrgentShotSeconds then F elseif _ then(if _.Magnitude>0.001 then if _:Dot(F)<0 then Vector3.zero else _ else _):Lerp(F,1-math.exp(-math.clamp(M,0,0.1)/J.PositionResponseSeconds))else F;if F.Magnitude<0.005 then o(true);return;end;if aE then if Q.walkFiltered~=q.character then Q.walkFiltered=q.character;g.FilterDescendantsInstances={q.character};end;g.CollisionGroup=q.root.CollisionGroup;_,KE,SE=q.root.Position,F.Unit*math.min(dE,3),_E.right*math.max(0.5,q.root.Size.X*0.4);if a[6]:Raycast(_,KE,g)or a[6]:Raycast(_+SE,KE,g)or a[6]:Raycast(_-SE,KE,g)then o(true);Q.allowPositioning=false;return;end;end;E.Controllers.SetMoveCommand(q.character,F);Q.ownedMove,Q.moveCharacter=F,q.character;a[1].keeperWalking=F;end;local function _(g)if type(g)~="table"then return;end;if g.Kind=="Movement"or g.Kind=="Removed"then if g.BallId~=E.Renderer.GetMatchBallId()then return;end;Q.nextPlanAt=0;local q=g.Kind=="Movement"and b(g.State)or nil;if q and(q.movementSequence~=nil or q.actionId~=nil or q.flightStartedAt~=nil)then if Q.keeperWait then if not(h(Q.keeperWait.trajectory,q))then Q.keeperWait=nil;end;else Q.keeperWait=nil;end;else Q.keeperWait=nil;end;else local q=g.Kind=="Owned"and g.OwnerUserId==a[3].UserId and(g.IsDiveCatch or g.IsGoalkeeperJumpCatch);if q then if Q.pending then if g.BallId==Q.pending.ballId then
 local lease=Q.pending.lease;
 if lease and lease==Q.motionLease and not lease.closed and lease.character==a[3].Character then ownedRecovery.Caught(lease,os.clock());end;
 Q.pending=nil;
end;end;end;end;end;local function g(q)local M=Q.pending;if M then if type(q)~="table"then return;elseif type(q.Command)~="table"then return;elseif q.Protocol~="ActionCommand"then return;elseif q.Phase~="ExecuteRejected"then return;elseif q.Command.ActionId~=(M.id or M.command.ActionId)then return;end;else return;end;M=math.max(0.25,tonumber(q.CooldownRemainingSeconds)or 0.25);M=if j(q.CooldownEndsAt)then math.max(M,q.CooldownEndsAt-a[6]:GetServerTimeNow())else M;Q.nextActionAt=math.max(Q.nextActionAt,os.clock()+M);M=Q.controller~=nil;B(true);if M then if a[3].Character then E.Presentation.Stop(a[3].Character);end;end;Q.pending=nil;end;-- Carrier-only geometry. Dimensions come from native CombatHitboxes.Parts;
-- never enlarge the Dive hitbox to make a predicted contact succeed.
local function keeperReadCarrierBody(character,actor,position,velocity,lead)
 local humanoid=character and character:FindFirstChildOfClass('Humanoid')
 local root=character and character:FindFirstChild('HumanoidRootPart')
 if not character or not character.Parent or not humanoid or humanoid.Health<=0 or not root or not root.Parent then return nil end
 local cf=E.Motion.GetCFrame(character)
 if typeof(cf)~='CFrame'or not W(cf.Position)or not W(position)or not W(velocity)then return nil end
 local floor=E.Grounding.GetStandingY(humanoid,root)
 if not j(floor)then return nil end
 local point=position+U(velocity)*(lead or 0)
 return{character=character,actor=actor,root=root,humanoid=humanoid,cf=cf+(point-cf.Position),
  position=point,velocity=velocity,floor=floor,airborne=not E.Controllers.IsLanded(character,humanoid)}
end

local function keeperBodyPose(body,seconds,gravity)
 local rise=body.airborne and math.max(body.floor-body.position.Y,body.velocity.Y*seconds-.5*gravity*seconds*seconds)or 0
 return body.cf+U(body.velocity)*seconds+Vector3.new(0,rise,0)
end

local function keeperBoxesOverlap(left,leftSize,right,rightSize)
 local delta=right.Position-left.Position
 local lh,rh=leftSize*.5,rightSize*.5
 if delta.Magnitude>lh.Magnitude+rh.Magnitude then return false end
 local la={left.RightVector,left.UpVector,left.LookVector}
 local ra={right.RightVector,right.UpVector,right.LookVector}
 local axes={la[1],la[2],la[3],ra[1],ra[2],ra[3]}
 for _,a in la do for _,b in ra do
  local cross=a:Cross(b)
  if cross.Magnitude>1e-6 then axes[#axes+1]=cross.Unit end
 end end
 local minimum=math.huge
 for _,axis in axes do
  local lr=math.abs(axis:Dot(la[1]))*lh.X+math.abs(axis:Dot(la[2]))*lh.Y+math.abs(axis:Dot(la[3]))*lh.Z
  local rr=math.abs(axis:Dot(ra[1]))*rh.X+math.abs(axis:Dot(ra[2]))*rh.Y+math.abs(axis:Dot(ra[3]))*rh.Z
  local overlap=lr+rr-math.abs(delta:Dot(axis))
  if overlap<0 then return false end
  minimum=math.min(minimum,overlap)
 end
 return true,minimum
end

-- Flat native Dive travel is monotone along its fixed launch direction.
-- A swept horizontal AABB may only reject impossible paths; actual contact
-- still requires the oriented native boxes below. This avoids simulating
-- every time step for actors standing entirely beside the Dive corridor.
local function keeperCarrierSweepsMayMeet(frame,plan,body,limit,direction)
 local hitbox=E.Hitboxes.SlideTackle
 local start=fE(frame,plan,0).Position
 local finish=fE(frame,plan,limit).Position
 local box=CFrame.lookAt(start,start+direction)*hitbox.CFrameOffset
 local half=hitbox.Size*.5
 local dx=math.abs(box.RightVector.X)*half.X+math.abs(box.UpVector.X)*half.Y+math.abs(box.LookVector.X)*half.Z
 local dz=math.abs(box.RightVector.Z)*half.X+math.abs(box.UpVector.Z)*half.Y+math.abs(box.LookVector.Z)*half.Z
 local center=box.Position;local ending=center+(finish-start)
 local minX,maxX=math.min(center.X,ending.X)-dx,math.max(center.X,ending.X)+dx
 local minZ,maxZ=math.min(center.Z,ending.Z)-dz,math.max(center.Z,ending.Z)+dz
 local travel=U(body.velocity)*limit
 for _,part in E.Combat.Parts do
  local cf=body.cf*part.CFrameOffset;local size=part.Size*.5
  local x=math.abs(cf.RightVector.X)*size.X+math.abs(cf.UpVector.X)*size.Y+math.abs(cf.LookVector.X)*size.Z
  local z=math.abs(cf.RightVector.Z)*size.X+math.abs(cf.UpVector.Z)*size.Y+math.abs(cf.LookVector.Z)*size.Z
  local p=cf.Position;local last=p+travel
  if math.min(p.X,last.X)-x<=maxX and math.max(p.X,last.X)+x>=minX
   and math.min(p.Z,last.Z)-z<=maxZ and math.max(p.Z,last.Z)+z>=minZ then return true end
 end
 return false
end

-- Fixed-orientation native boxes move along native Dive/body trajectories.
-- Cache their separating axes once per query, bracket between samples, then
-- confirm/refine against the actual curved poses. Search bounds are never
-- accepted as contact and native hitbox dimensions remain unchanged.
local function keeperCarrierBodyContact(frame,plan,body,limit)
 local hitbox=E.Hitboxes.SlideTackle
 local direction=keeperCarrierDirection(plan)
 if not keeperCarrierSweepsMayMeet(frame,plan,body,limit,direction)then return nil end
 local root0=fE(frame,plan,0).Position
 if(root0-frame.context.goal.Position):Dot(frame.context.forward)<-.5 or(frame.zone and not P(frame.zone,root0))then return nil end
 local box0=CFrame.lookAt(root0,root0+direction)*hitbox.CFrameOffset
 local body0=keeperBodyPose(body,0,frame.gravity)
 local left={box0.RightVector,box0.UpVector,box0.LookVector}
 local half=hitbox.Size*.5
 local parts={}
 for _,part in E.Combat.Parts do
  local pose=body0*part.CFrameOffset
  local right={pose.RightVector,pose.UpVector,pose.LookVector}
  local size=part.Size*.5
  local axes={left[1],left[2],left[3],right[1],right[2],right[3]}
  for _,a in left do for _,b in right do
   local cross=a:Cross(b)
   if cross.Magnitude>1e-6 then axes[#axes+1]=cross.Unit end
  end end
  local projections={}
  local initialClearance=math.huge
  for _,axis in axes do
   local radius=math.abs(axis:Dot(left[1]))*half.X+math.abs(axis:Dot(left[2]))*half.Y+math.abs(axis:Dot(left[3]))*half.Z
    +math.abs(axis:Dot(right[1]))*size.X+math.abs(axis:Dot(right[2]))*size.Y+math.abs(axis:Dot(right[3]))*size.Z
   local origin=(pose.Position-box0.Position):Dot(axis)
   initialClearance=math.min(initialClearance,radius-math.abs(origin))
   projections[#projections+1]={axis=axis,radius=radius,origin=origin}
  end
  -- Current overlap needs no future path or remaining body-part projections.
  if initialClearance>=0 then return 0,body0.Position,initialClearance end
  parts[#parts+1]=projections
 end
 local function sample(seconds)
  local root=fE(frame,plan,seconds).Position
  local target=keeperBodyPose(body,seconds,frame.gravity).Position
  local allowed=(root-frame.context.goal.Position):Dot(frame.context.forward)>=-.5 and(not frame.zone or P(frame.zone,root))
  return target-body0.Position-(root-root0),target,allowed
 end
 local function hit(projections,shift)
  local clearance=math.huge
  for _,v in projections do
   local overlap=v.radius-math.abs(v.origin+shift:Dot(v.axis))
   if overlap<0 then return false end
   clearance=math.min(clearance,overlap)
  end
  return true,clearance
 end
 local previous=Vector3.zero
 if limit<=0 then return nil end
 local count=math.max(1,math.ceil(limit/.01))
 local before=0
 for index=1,count do
  local seconds=limit*index/count
  local shift,_,nextAllowed=sample(seconds)
  local change=shift-previous
  local best,bestPoint,bestClearance
  for _,part in parts do
   local enter,leave=0,1
   for _,v in part do
    local start=v.origin+previous:Dot(v.axis)
    local delta=change:Dot(v.axis)
    if math.abs(delta)<1e-10 then
     if math.abs(start)>v.radius then enter=2;break end
    else
     local a=(-v.radius-start)/delta
     local b=(v.radius-start)/delta
     if a>b then a,b=b,a end
     enter=math.max(enter,a);leave=math.min(leave,b)
     if enter>leave then break end
    end
   end
   if enter<=leave and leave>=0 and enter<=1 then
    enter=math.clamp(enter,0,1);leave=math.clamp(leave,0,1)
    for _,alpha in {enter,(enter+leave)*.5,leave}do
     local at=before+(seconds-before)*alpha
     if best and at>=best then continue end
     local actual,target,inside=sample(at)
     local yes,clearance=hit(part,actual)
     if yes and inside then
      -- <=0.157ms bracket at the normal 10ms step. Test actual native poses,
      -- rather than calling linear interpolation an authoritative collision.
      local low,high=before,at
      for _=1,6 do
       local mid=(low+high)*.5
       local candidate,position,valid=sample(mid)
       local found,depth=hit(part,candidate)
       if valid and found then high=mid;target=position;clearance=depth else low=mid end
      end
      if not best or high<best then best,bestPoint,bestClearance=high,target,clearance end
      break
     end
    end
   end
  end
  if best then return best,bestPoint,bestClearance end
  if not nextAllowed then return nil end
  before,previous=seconds,shift
 end
 return nil
end

-- Collect identity/motion once per frame. Defer body/ground queries until an
-- actor can enter this particular assisted Dive, including display-time lead.
local function keeperCarrierRivals(frame)
 if frame.carrierRivals then return frame.carrierRivals end
 local result,seen={},{}
 local function add(character,actor)
  if not character or seen[character]or character==frame.character or character==frame.target or not character.Parent then return end
  seen[character]=true
  local humanoid=character:FindFirstChildOfClass('Humanoid')
  if humanoid and humanoid.Health<=0 then return end
  actor=actor or E.Actors.GetFromCharacter(character)
  if not actor or not n(actor,character)or E.Motion.GetContext(character)~=frame.motionContext then return end
  local position=E.Motion.GetPosition(character)
  if not W(position)then return end
  local velocity=E.Motion.GetVelocity(character)
  local delay=E.Motion.GetDisplayDelaySeconds(character)
  delay=(j(delay)and math.clamp(delay,0,.5)or 0)*math.clamp(a[5].AutoTackleLead or 100,0,200)/100
  result[#result+1]={character=character,actor=actor,rawPosition=position,velocity=velocity,lead=delay,
   position=position+(W(velocity)and U(velocity)*delay or Vector3.zero)}
 end
 for _,actor in a[8]:GetPlayers()do add(actor.Character,actor)end
 local characters=a[6]:FindFirstChild('Characters')
 local function folder(node)
  if node then for _,child in node:GetChildren()do if child:IsA('Model')then add(child)end end end
 end
 folder(characters);folder(characters and characters:FindFirstChild('Players'));folder(characters and characters:FindFirstChild('NPCs'))
 frame.carrierRivals=result
 return result
end

local function keeperCarrierIsFirst(frame,plan,contactTime)
 -- Both contacts are refined below 0.16ms; keep a 1ms ordering margin.
 local horizon=contactTime+.001
 local origin=plan.origin.Position
 local distance=U(fE(frame,plan,horizon).Position-origin).Magnitude
 local hitbox=E.Hitboxes.SlideTackle
 local bodyReach=0
 for _,part in E.Combat.Parts do
  bodyReach=math.max(bodyReach,part.CFrameOffset.Position.Magnitude+part.Size.Magnitude*.5)
 end
 local reach=distance+hitbox.CFrameOffset.Position.Magnitude+hitbox.Size.Magnitude*.5+bodyReach
 for _,candidate in keeperCarrierRivals(frame)do
  local velocityKnown=W(candidate.velocity)
  local move=velocityKnown and U(candidate.velocity).Magnitude*horizon or 0
  if U(candidate.position-origin).Magnitude<=reach+move then
   if not candidate.bodyRead then
    candidate.bodyRead=true
    candidate.body=keeperReadCarrierBody(candidate.character,candidate.actor,candidate.rawPosition,candidate.velocity,candidate.lead)
   end
   if not candidate.body then return false end
   local earlier=keeperCarrierBodyContact(frame,plan,candidate.body,horizon)
   if earlier then
    Q.lastCloseBlocker=candidate.actor.UserId
    Q.closeOtherActorRejects=(Q.closeOtherActorRejects or 0)+1
    return false
   end
  end
 end
 return true
end

local function keeperCarrierAssist(frame,plan)
 if type(E.Assist.GetBodyAssist)~='function'then return nil end
 local body=frame.targetBody
 local result=E.Assist.GetBodyAssist(frame.root,plan.direction,{
  Position=body.position,Velocity=body.velocity,GroundY=body.floor})
 if not result then return nil end
 for _,key in {'ExtraDistance','InitialVerticalVelocity','Gravity','TravelScale','YawRadians'}do
  if not j(result[key])then return nil end
 end
 result=table.clone(result)
 E.Assist.DropBlockedLaunchYaw(frame.root,plan.direction,result)
 return result
end

local keeperCarrierReady=C
local function keeperCloseReject(reason)
 Q.lastCloseReason=reason
 return nil
end
local function q(character,root,humanoid,ball)
 local now=os.clock()
 Q.lastCloseReadAt=now
 if not a[5].KeeperCloseRush then return keeperCloseReject('close rush disabled')end
 if Q.rushFailed then
  if now<(Q.rushRetryAt or 0)then return keeperCloseReject('close rush error backoff')end
  Q.rushFailed=nil
 end
 if not Q.focused then return keeperCloseReject('window unfocused')end
 if not j(ball.owner)or ball.owner==a[3].UserId then return keeperCloseReject('no opposing carrier')end
 if E.Renderer.GetOwnedUserId()~=ball.owner then return keeperCloseReject('owner changed')end
 if now<Q.nextActionAt then return keeperCloseReject('native dive cooldown')end
 if Q.jump or Q.motionLease then return keeperCloseReject('save already active')end
 if not C(character,humanoid)or not E.Role.IsGoalkeeper()then return keeperCloseReject('keeper unavailable')end
 if y()then return keeperCloseReject('manual jump priority')end
 local actor=E.Actors.GetByUserId(ball.owner)
 if not actor or actor.UserId~=ball.owner then return keeperCloseReject('actor does not match current owner')end
 local target=E.Actors.GetCharacter(actor)
 local targetHumanoid=target and target:FindFirstChildOfClass('Humanoid')
 if not target or not target.Parent or not targetHumanoid or targetHumanoid.Health<=0 then return keeperCloseReject('invalid carrier')end
 if not n(actor,target)then return keeperCloseReject('friendly carrier')end
 if E.Dribble.IsDribbling(target)then return keeperCloseReject('carrier dodge protected')end
 local position,velocity=E.Motion.GetPosition(target),E.Motion.GetVelocity(target)
 if not W(position)or not W(velocity)then return keeperCloseReject('invalid carrier motion')end
 local delay=E.Motion.GetDisplayDelaySeconds(target)
 delay=(j(delay)and math.clamp(delay,0,.5)or 0)*math.clamp(a[5].AutoTackleLead or 100,0,200)/100
 local motionContext=E.Motion.GetContext(character)
 if not motionContext or E.Motion.GetContext(target)~=motionContext then return keeperCloseReject('carrier in different motion context')end
 local targetBody=keeperReadCarrierBody(target,actor,position,velocity,delay)
 local distanceNative=E.Dive.GetDistance(character)
 if not targetBody or not j(distanceNative)or distanceNative<=0 then return keeperCloseReject('invalid native carrier body')end
 local predicted=targetBody.position
 local offset=U(predicted-root.Position)
 local distance=offset.Magnitude
 local range=j(a[5].KeeperCloseRange)and math.clamp(a[5].KeeperCloseRange,3,25)or J.RushRange
 -- Admission only: a closing carrier outside the static radius can enter the
 -- native Dive hitbox during its contact window. The actual swept/contact
 -- planner below still has to prove a reachable, unobstructed collision.
 local closing=distance>.001 and math.max(0,-U(velocity):Dot(offset.Unit))or 0
 local horizon=math.min(J.RushContactLimit,E.Dive.Constants.HitboxCurveSeconds)
 Q.lastCloseDistance=U(position-root.Position).Magnitude
 Q.lastClosePredictedDistance=distance;Q.lastCloseDisplayDelay=delay
 Q.lastCloseSearchRange=a[5].KeeperCarrierSilentAim==true and range or math.min(30,range+closing*horizon)
 if distance>Q.lastCloseSearchRange then return keeperCloseReject('carrier outside reachable search')end
 local ballPosition=E.Renderer.GetPosition()
 if not W(ballPosition)or(ballPosition-position).Magnitude>7 then return keeperCloseReject('ball detached from carrier')end
 local context=w(root)
 if not context or(predicted-context.goal.Position):Dot(context.forward)<0 then return keeperCloseReject('carrier beyond defended goal')end
 local floor=E.Grounding.GetStandingY(humanoid,root)
 if not j(floor)then return keeperCloseReject('no native ground height')end
 local camera=a[6].CurrentCamera
 Q.lastCloseReason='checking native contact'
 return {character=character,root=root,humanoid=humanoid,rootCF=root.CFrame,floorY=floor,context=context,
  target=target,targetActor=actor,targetBody=targetBody,motionContext=motionContext,carrierDistance=distanceNative,targetPosition=predicted,targetVelocity=U(velocity),targetRise=velocity.Y,
  targetAirborne=not E.Controllers.IsLanded(target,targetHumanoid),gravity=a[6].Gravity,
  cameraCF=camera and camera.CFrame or root.CFrame,halfWidth=r(context),zone=Z(context),owner=ball.owner,ballId=ball.ballId}
end;
local function y(B,M)local C,F=B:Dot(M.forward),B:Dot(M.right);if C<-0.2 then return false;end;B=a[5].KeeperDiveFilter;if B=="Forward"then return C>0.9;end;if B=="Left"then return F<-0.35;end;if B=="Right"then return F>0.35;end;if B=="Left + Right"then return math.abs(F)>0.35;end;return true;end;local function B()if not(Q.tackleBox)then local M,C,F=math.huge,-math.huge,math.huge;for t,t in E.Combat.Parts,nil,nil do M,C=math.min(M,t.CFrameOffset.Y-t.Size.Y*0.5),math.max(C,t.CFrameOffset.Y+t.Size.Y*0.5);F=math.min(F,t.Size.X,t.Size.Z);end;local t=E.Hitboxes.SlideTackle;assert(j(C-M)and j(F)and W(t.Size));Q.tackleBox={Size=t.Size+Vector3.new(F,C-M,F),CFrameOffset=t.CFrameOffset};Q.tackleBodyHeight=(C+M)*0.5;end;return Q.tackleBox,Q.tackleBodyHeight;end;local function M(C,F)
 return keeperCarrierBodyContact(C,F,C.targetBody,math.min(J.RushContactLimit,E.Dive.Constants.HitboxCurveSeconds))
end;
local function B(C,F,t)local b=C.context;local h=F:Dot(b.forward);if h>=0 then return true;end;local aE=t-b.goal.Position;t=aE:Dot(b.forward);if t<=0 then return false;end;local KE=aE:Dot(b.right)+F:Dot(b.right)*t/-h;return math.abs(KE)>C.halfWidth+E.Physics.BallRadius;end;-- Native body travel and the contact line must both be unobstructed. A body
-- overlap at time zero is still on the other side of a wall if this line hits.
local function C(frame,plan,contactTime)
 local ignored={frame.character,frame.target}
 local ball=E.Renderer.GetBall()
 if ball then ignored[#ignored+1]=ball end
 z.FilterDescendantsInstances=ignored
 z.CollisionGroup=frame.root.CollisionGroup
 local direction=keeperCarrierDirection(plan)
 local side=Vector3.new(-direction.Z,0,direction.X)*math.max(.5,frame.root.Size.X*.4)
 local previous=frame.root.Position
 local seconds=0
 while seconds<contactTime-1e-6 do
  seconds=math.min(contactTime,seconds+.05)
  local position=fE(frame,plan,seconds).Position
  local delta=position-previous
  if delta.Magnitude>.001 then
   if a[6]:Raycast(previous,delta,z)or a[6]:Raycast(previous+side,delta,z)
    or a[6]:Raycast(previous-side,delta,z)then return false end
  end
  previous=position
 end
 local target=keeperBodyPose(frame.targetBody,contactTime,frame.gravity).Position
 local contact=target-previous
 return contact.Magnitude<=.001 or not a[6]:Raycast(previous,contact,z)
end;

local function z(frame)
 local toward=p(frame.targetPosition-frame.root.Position,frame.context.forward)
 local look=p(frame.rootCF.LookVector)
 local best
 local function consider(plan)
  local direction=keeperCarrierDirection(plan)
  if not y(direction,frame.context)then return end
  local at,point,clearance
  if direction:Dot(toward)>0 then at,point,clearance=M(frame,plan)
  else at,point,clearance=keeperCarrierBodyContact(frame,plan,frame.targetBody,0)end
  if direction:Dot(toward)<=0 and at~=0 then return end
  if at==nil or not B(frame,direction,point)or not C(frame,plan,at)or not keeperCarrierIsFirst(frame,plan,at)then return end
  plan.contactTime=at;plan.clearance=clearance
  local preferred=at==0 and frame.context.forward or toward
  plan.score=at+.08*(1-direction:Dot(preferred))-.02*math.min(clearance or 0,1)
  if not best or plan.score<best.score then best=plan end
 end
 if a[5].KeeperCarrierSilentAim==true then
  local choice=E.Dive.GetDirectionChoiceByName('F')
  local plan={kind='DIVE',name='F',choice=choice,direction=toward,origin=frame.rootCF,delay=0,
   silentOwner=true,ownerBasis=CFrame.lookAt(frame.root.Position,frame.root.Position+toward)}
  consider(plan)
  local assist=keeperCarrierAssist(frame,plan)
  if assist then local assisted=table.clone(plan);assisted.assist=assist;consider(assisted)end
  if best then return best end
 end
 for _,name in s do
  local choice=E.Dive.GetDirectionChoiceByName(name)
  local direction=E.Dive.GetWorldDirection(choice,frame.cameraCF,look)
  if y(direction,frame.context)then
   local plan={kind='DIVE',name=name,choice=choice,direction=direction,origin=frame.rootCF,delay=0}
   consider(plan)
   local assist=keeperCarrierAssist(frame,plan)
   if assist then local assisted=table.clone(plan);assisted.assist=assist;consider(assisted)end
  end
 end
 return best
end;
-- Re-evaluate only the chosen native direction with current carrier motion.
-- This is not another eight-direction search and does not change native reach.
local function keeperRevalidateCarrierPlan(character,root,humanoid,ball,oldFrame,oldPlan)
 local fresh=q(character,root,humanoid,ball)
 if not fresh then return nil end
 if fresh.target~=oldFrame.target or fresh.owner~=oldFrame.owner or fresh.ballId~=oldFrame.ballId
  or fresh.context.goal~=oldFrame.context.goal or fresh.context.team~=oldFrame.context.team then
  keeperCloseReject('carrier context changed before dive');return nil
 end
 local direction=oldPlan.silentOwner and p(fresh.targetPosition-root.Position,fresh.context.forward)
  or E.Dive.GetWorldDirection(oldPlan.choice,fresh.cameraCF,p(root.CFrame.LookVector))
 if not W(direction)or not y(direction,fresh.context)then
  keeperCloseReject('carrier left selected dive direction');return nil
 end
 local plan=table.clone(oldPlan)
 plan.direction=direction;plan.origin=fresh.rootCF;
 if plan.silentOwner then plan.ownerBasis=CFrame.lookAt(root.Position,root.Position+direction)end
 plan.assist=oldPlan.assist and keeperCarrierAssist(fresh,plan)or nil
 local assistedDirection=keeperCarrierDirection(plan)
 if not W(assistedDirection)or not y(assistedDirection,fresh.context)then
  keeperCloseReject('fresh carrier assist changed allowed direction');return nil
 end
 local contactTime,contactPoint=M(fresh,plan)
 if assistedDirection:Dot(p(fresh.targetPosition-root.Position,fresh.context.forward))<=0 and contactTime~=0 then
  keeperCloseReject('carrier left selected dive direction');return nil
 end
 if contactTime==nil or not B(fresh,keeperCarrierDirection(plan),contactPoint)or not C(fresh,plan,contactTime)or not keeperCarrierIsFirst(fresh,plan,contactTime)then
  keeperCloseReject('carrier contact no longer reachable');return nil
 end
 plan.contactTime=contactTime
 return plan,fresh
end
-- Keep native Role.Dive's locks, cooldown, command and cleanup. Only its own
-- synchronous Run call gets the already verified carrier assist and basis.
-- No camera writes, no retargeting to another player/flight after launch.
-- Native Role.Dive still owns cooldowns, locks, presentation and the command.
-- A silent owner plan supplies the same direction to its command AND motion.
-- These three synchronous adapters are restored on every exit; camera untouched.
local function keeperFinalCarrierContact(character,plan,frame)
 local fresh=q(character,frame.root,frame.humanoid,{owner=frame.owner,ballId=frame.ballId})
 if not fresh or fresh.target~=frame.target or fresh.context.goal~=frame.context.goal
  or fresh.context.team~=frame.context.team or fresh.carrierDistance~=frame.carrierDistance then return false end
 local checked=table.clone(plan);checked.origin=fresh.rootCF
 local direction=keeperCarrierDirection(checked)
 if not W(direction)or not y(direction,fresh.context)then return false end
 local at,point=M(fresh,checked)
 if at==nil or direction:Dot(p(fresh.targetPosition-fresh.root.Position,fresh.context.forward))<=0 and at~=0 then return false end
 return B(fresh,direction,point)and C(fresh,checked,at)and keeperCarrierIsFirst(fresh,checked,at)
end
local function keeperCarrierTransport(character,plan,frame)
 local original=E.Dive.Run
 local oldChoice,oldDirection=E.Dive.GetDirectionChoice,E.Dive.GetWorldDirection
 local called=false
 local function ownerCurrent()
  local actor=E.Actors.GetByUserId(frame.owner)
  return E.Renderer.GetOwnedUserId()==frame.owner and E.Renderer.GetMatchBallId()==frame.ballId
   and actor and actor.UserId==frame.owner and E.Actors.GetCharacter(actor)==frame.target and frame.target.Parent
   and frame.target:FindFirstChild('HumanoidRootPart')==frame.targetBody.root
   and frame.target:FindFirstChildOfClass('Humanoid')==frame.targetBody.humanoid
   and E.Motion.GetContext(frame.target)==frame.motionContext
   and frame.targetBody.humanoid.Health>0 and n(actor,frame.target)and not E.Dribble.IsDribbling(frame.target)
 end
 if not ownerCurrent()then return true,false end
 local silent=plan.silentOwner==true
 local replacementChoice=function(move,camera,look)
  if silent and W(move)and move.Magnitude>.001 and move.Unit:Dot(plan.direction)>.9999 then return plan.choice end
  return oldChoice(move,camera,look)
 end
 local replacementDirection=function(choice,camera,look)
  if silent and choice==plan.choice then return plan.direction end
  return oldDirection(choice,camera,look)
 end
 local replacement=function(root,humanoid,choice,basis,options)
  if root~=frame.root or humanoid~=frame.humanoid or called then return original(root,humanoid,choice,basis,options)end
  called=true
  if not ownerCurrent()then return nil end
  if not keeperFinalCarrierContact(character,plan,frame)then
   Q.finalCloseContactRejects=(Q.finalCloseContactRejects or 0)+1
   keeperCloseReject('carrier contact changed during native preparation');return nil
  end
  local camera=silent and plan.ownerBasis or basis()
  local direction=oldDirection(choice,camera,p(root.CFrame.LookVector))
  if not W(direction)or direction:Dot(plan.direction)<.9999 then return nil end
  local cfg=table.clone(options or{})
  cfg.Assist=plan.assist and table.clone(plan.assist)or nil
  cfg.OnCurveUpdated=nil
  cfg.ForbiddenCarrierOwner=frame.owner
  Q.lastCloseLockedOwner=frame.owner
  Q.lastCloseSilentAim=silent
  return original(root,humanoid,choice,function()return camera end,cfg)
 end
 E.Dive.Run=replacement
 if silent then E.Dive.GetDirectionChoice=replacementChoice;E.Dive.GetWorldDirection=replacementDirection end
 local ok,nativeOK,accepted=pcall(T,character,plan,frame.cameraCF,p(frame.rootCF.LookVector))
 if E.Dive.Run==replacement then E.Dive.Run=original end
 if E.Dive.GetDirectionChoice==replacementChoice then E.Dive.GetDirectionChoice=oldChoice end
 if E.Dive.GetWorldDirection==replacementDirection then E.Dive.GetWorldDirection=oldDirection end
 if not ok then return false,false end
 return nativeOK,accepted==true and called
end

-- Cheap range-edge read on owned-ball frames. Only entry bypasses the 30Hz
-- search interval; repeated in-range frames do not repeat the costly planner.
local function keeperCarrierEnteredRadius(root,ball)
 if a[5].KeeperCarrierSilentAim~=true or not a[5].KeeperCloseRush then return false end
 local actor=ball.owner and E.Actors.GetByUserId(ball.owner)
 local target=actor and actor.UserId==ball.owner and E.Actors.GetCharacter(actor)
 local position=target and E.Motion.GetPosition(target)
 local velocity=target and E.Motion.GetVelocity(target)
 local inside=false
 if W(position)and W(velocity)then
  local delay=E.Motion.GetDisplayDelaySeconds(target)
  delay=(j(delay)and math.clamp(delay,0,.5)or 0)*math.clamp(a[5].AutoTackleLead or 100,0,200)/100
  local range=j(a[5].KeeperCloseRange)and math.clamp(a[5].KeeperCloseRange,3,25)or J.RushRange
  inside=U(position+U(velocity)*delay-root.Position).Magnitude<=range
 end
 local entered=inside and not Q.closeBoundaryInside
 Q.closeBoundaryInside=inside
 if entered then Q.closeRadiusEntries=(Q.closeRadiusEntries or 0)+1;Q.lastCloseRadiusEntryAt=os.clock()end
 return entered
end

local function s(character,root,humanoid,ball)
 local started=os.clock()
 -- The normal search already ran at 30 Hz; throttle admission reads as well.
 -- A different owner, ball or character bypasses the old owner's throttle.
 if Q.closePlanOwner~=ball.owner or Q.closePlanBall~=ball.ballId or Q.closePlanCharacter~=character then
  Q.closePlanOwner=ball.owner;Q.closePlanBall=ball.ballId;Q.closePlanCharacter=character
  Q.nextClosePlanAt=0;Q.closeRefusedUntil=0;Q.closeBoundaryInside=nil
 end
 if started<(Q.closeRefusedUntil or 0)then return false end
 local entered=keeperCarrierEnteredRadius(root,ball)
 if started<(Q.nextClosePlanAt or 0)and not entered then return false end
 Q.nextClosePlanAt=started+1/30
 local frame=q(character,root,humanoid,ball)
 if not frame then return false end
 Q.closeChecks=(Q.closeChecks or 0)+1
 local plan=z(frame)
 if not plan then keeperCloseReject('no verified native carrier contact');return false end
 if os.clock()-started>.09 then
  Q.closeStalePlanRejects=(Q.closeStalePlanRejects or 0)+1
  keeperCloseReject('carrier plan aged before dive');return false
 end
 plan,frame=keeperRevalidateCarrierPlan(character,root,humanoid,ball,frame,plan)
 if not plan then Q.closeContactRechecksRejected=(Q.closeContactRechecksRejected or 0)+1;return false end
 if os.clock()-started>.09 then
  Q.closeStalePlanRejects=(Q.closeStalePlanRejects or 0)+1
  keeperCloseReject('carrier recheck aged before dive');return false
 end
 if E.Renderer.GetOwnedUserId()~=frame.owner or E.Renderer.GetMatchBallId()~=frame.ballId then
  keeperCloseReject('owner changed before dive');return false
 end
 if not keeperCarrierReady(character,humanoid)or V(character,root)or E.Dribble.IsDribbling(frame.target)then
  keeperCloseReject('action blocked before dive');return false
 end
 Q.lastClosePlan={direction=plan.direction,name=plan.name,score=plan.score,owner=frame.owner,
  at=os.clock(),contactTime=plan.contactTime}
 Q.closeAttempts=(Q.closeAttempts or 0)+1
 if Q.ownedMove then o(true)end
 local ok,accepted=keeperCarrierTransport(character,plan,frame)
 if not ok then
  Q.rushFailed=true;Q.rushRetryAt=os.clock()+1;pcall(E.Role.Cleanup)
  keeperCloseReject('native dive error');return false
 end
 if not accepted then
  -- Only a refused local request backs off. First/accepted actions acquire no
  -- extra delay; the actual native repeat cooldown below stays authoritative.
  Q.closeRefusedUntil=os.clock()+1/30
  Q.closeNativeRefusals=(Q.closeNativeRefusals or 0)+1
  keeperCloseReject('native dive refused');return false
 end
 Q.closeRefusedUntil=0
 Q.closeAccepted=(Q.closeAccepted or 0)+1;Q.lastCloseReason='native carrier dive accepted'
 Q.nextActionAt=math.max(Q.nextActionAt,os.clock()+keeperRepeatSeconds())
 Q.nextPlanAt=0;Q.allowPositioning=false;Q.pending=nil
 return true
end;

Q.closeProbe=function()
 local character=a[3].Character
 local root=character and character:FindFirstChild('HumanoidRootPart')
 local humanoid=character and character:FindFirstChildOfClass('Humanoid')
 if not root or not humanoid then return {reason='no character',actionsSent=false}end
 local frame=q(character,root,humanoid,G())
 local plan=frame and z(frame)
 if frame and not plan then keeperCloseReject('no verified native carrier contact')end
 return {reason=Q.lastCloseReason,actionsSent=false,distance=Q.lastCloseDistance,
  predictedDistance=Q.lastClosePredictedDistance,searchRange=Q.lastCloseSearchRange,plan=plan and {name=plan.name,direction=tostring(plan.direction),score=plan.score}}
end;
local function z(p,y,q)local T=U(q)*J.CoverageLeadSeconds;q=y+(if T.Magnitude>J.CoverageMaximumLead then T.Unit*J.CoverageMaximumLead else T)-p.goal.Position;local T,B,M=q:Dot(p.right),q:Dot(p.forward),r(p);if B<=2 then return nil;elseif B>J.CoverageRange then return nil;end;q,y=math.min(math.clamp(B*0.3,J.CoverageMinimumDepth,math.max(J.CoverageMinimumDepth,J.HomeDepth)),B-1.25),Vector3.new(-M-T,0,-B).Unit+Vector3.new(M-T,0,-B).Unit;if math.abs(y.Z)<1.0E-4 then return nil;end;local C=math.max(0.5,M-1.5);return p.goal.Position+p.forward*q+p.right*math.clamp(T+(q-B)*y.X/y.Z,-C,C);end;-- A pass is still free: cover an actually predicted opposing receiver without
-- pretending that they already own/claimed the ball and without sending Dive.
-- Native receive-hitbox timing supplies the receiver; native goal-angle
-- coverage supplies the walking target. A real threatened goal stays priority.
-- A free pass need not have a confirmed receiver to require a lateral step.
-- This function never sends an action and never follows a speculative kick.
local function keeperBallCover(frame,dt)
 if not a[5].KeeperAutoPosition or a[5].KeeperTrackBall~=true or not Q.focused
  or frame.goalPosition~=nil and not frame.miss or frame.loose
  or not frame.state or frame.state.Mode=='Resting' then return false end
 if not keeperCarrierReady(frame.character,frame.humanoid)or Q.jump or Q.controller or Q.motionLease
  or V(frame.character,frame.root)or not E.Controllers.IsLanded(frame.character,frame.humanoid)
  or not keeperFinalFlightCurrent(frame)then return false end
 local context=frame.context
 local offset=frame.root.Position-context.goal.Position
 if offset:Dot(context.forward)<-1 or offset:Dot(context.forward)>J.CoverageRange
  or math.abs(offset:Dot(context.right))>r(context)+22 then return false end
 local elapsed=math.max(0,os.clock()-frame.readClock)
 local sampled=E.Physics.GetStateAtTime(frame.state,frame.at+elapsed,frame.world,{})
 local point=sampled and sampled.Position
 if not W(point)then return false end
 local ballOffset=point-context.goal.Position
 if ballOffset:Dot(context.forward)<=2 or ballOffset:Dot(context.forward)>J.CoverageRange then return false end
 -- Native 100 ms forecast follows rebounds/curves; bounded displacement avoids
 -- chasing a fast cross to a distant, unconfirmed receiver.
 local nextState=E.Physics.GetStateAtTime(frame.state,frame.at+elapsed+J.CoverageLeadSeconds,frame.world,{})
 if nextState and W(nextState.Position)then
  local delta=U(nextState.Position-point)
  point+=delta.Magnitude>J.CoverageMaximumLead and delta.Unit*J.CoverageMaximumLead or delta
 end
 local target=z(context,point,Vector3.zero)
 if not target or not keeperFinalFlightCurrent(frame)then return false end
 local cover={isCoverage=true,isPassCoverage=true,isBallCoverage=true,character=frame.character,
  root=frame.root,humanoid=frame.humanoid,context=context,coverageTarget=target,rushOut=false,
  state={Position=point},flightKey=frame.flightKey,readClock=frame.readClock,goalFrame=context.goal.CFrame}
 Q.ballCoverFrame=cover;Q.followFrames=(Q.followFrames or 0)+1
 Q.lastPositionReason='following native free-ball flight'
 Q.allowPositioning=true;m(cover,dt)
 return true
end

local function keeperBuildPassCover(frame,dt)
 local settings=a[5]
 if not settings.KeeperPreShotCoverage or not settings.KeeperAutoPosition or not frame.pass
  or frame.state and frame.state.Mode=='Resting'
  or frame.goalPosition~=nil and not frame.miss then return false end
 if not keeperCarrierReady(frame.character,frame.humanoid)or Q.jump or Q.controller or Q.motionLease
  or V(frame.character,frame.root)or not E.Controllers.IsLanded(frame.character,frame.humanoid)then return false end
 if not keeperFinalFlightCurrent(frame)then return false end
 local now=os.clock()
 local key=Q.passCoverKey
 local same=key and key.character==frame.character and key.root==frame.root
  and key.ballId==frame.ballId and key.flightKey==frame.flightKey and key.world==frame.world
  and key.goal==frame.context.goal and key.team==frame.context.team
  and key.goalFrame==frame.context.goal.CFrame and h(key.trajectory,frame.sourceTrajectory)
 if same and now<(Q.passCoverNextAt or 0)then
  local cover=Q.passCoverFrame
  if cover and cover.target.Parent and cover.targetHumanoid.Health>0
   and n(cover.targetActor,cover.target)and not E.Dribble.IsDribbling(cover.target)
   and now-cover.readClock<J.CachedFrameMaxAge then
   Q.allowPositioning=true;m(cover,dt);return true
  end
  return false
 end
 Q.passCoverKey={character=frame.character,root=frame.root,ballId=frame.ballId,flightKey=frame.flightKey,
  world=frame.world,goal=frame.context.goal,team=frame.context.team,goalFrame=frame.context.goal.CFrame,
  trajectory=frame.sourceTrajectory}
 Q.passCoverNextAt=now+1/J.CoverageUpdateHz;Q.passCoverFrame=nil
 Q.passCoverChecks=(Q.passCoverChecks or 0)+1
 local points=frame.passCoverageSamples or KE(frame,J.PredictionHorizon)
 local eta=keeperReceiverTime(frame,nil,points)
 if not j(eta)or eta<=0 or eta>J.PredictionHorizon or frame.receiverScanFailed
  or frame.receiverContextMissing then Q.lastPassCoverReason='no reliable receiver';return false end
 local target=frame.receiverCharacter
 local actor=frame.receiverActor or(target and E.Actors.GetFromCharacter(target))
 local humanoid=target and target:FindFirstChildOfClass('Humanoid')
 if not target or not target.Parent or not actor or not humanoid or humanoid.Health<=0
  or not n(actor,target)or E.Dribble.IsDribbling(target)then
  Q.lastPassCoverReason='receiver unavailable or friendly';return false
 end
 local context=frame.context
 local keeperOffset=frame.root.Position-context.goal.Position
 local depth=keeperOffset:Dot(context.forward)
 if depth< -1 or depth>J.CoverageRange or math.abs(keeperOffset:Dot(context.right))>r(context)+22 then
  Q.lastPassCoverReason='outside coverage area';return false
 end
 local receiving=E.Physics.GetStateAtTime(frame.state,frame.at+eta,frame.world,{})
 local point=receiving and receiving.Position
 if not W(point)then Q.lastPassCoverReason='invalid receive point';return false end
 local targetPosition=z(context,point,Vector3.zero)
 if not targetPosition then Q.lastPassCoverReason='receiver outside defended angle';return false end
 -- Solver cost or a new source must not turn walking into stale chasing.
 if not keeperFinalFlightCurrent(frame)then return false end
 local cover={isCoverage=true,isPassCoverage=true,character=frame.character,root=frame.root,humanoid=frame.humanoid,
  context=context,target=target,targetActor=actor,targetHumanoid=humanoid,owner=actor.UserId,ballId=frame.ballId,
  phase='MOVEMENT',coverageTarget=targetPosition,rushOut=false,state={Position=point},
  flightKey=frame.flightKey,readClock=frame.readClock,goalFrame=context.goal.CFrame}
 Q.passCoverFrame=cover;Q.lastPassCoverReason='covering predicted opposing receiver'
 Q.lastPassCoverOwner=actor.UserId;Q.lastPassCoverEta=eta
 Q.allowPositioning=true;m(cover,dt)
 return true
end

local function keeperPassCover(frame,dt)
 if not keeperCoverageReady()then return false end
 local ok,result=pcall(function()if keeperBallCover(frame,dt)then return true end;return keeperBuildPassCover(frame,dt)end)
 if not ok then keeperCoverageError(result);return false end
 return result
end
local function keeperCoverageOnlyPass(frame)
 return not keeperPassInterceptionEnabled and frame.pass
  and(not frame.state or frame.state.Mode~='Resting')
  and(frame.goalPosition==nil or frame.miss)
end
-- This path cannot send Dive or Jump. Preserve natural receipt, then cover the
-- receiving striker. Real goal crossings use the unchanged native save search.
local function keeperPlanPassCoverage(frame,dt)
 if not keeperCoverageOnlyPass(frame)then return false end
 Q.passPlanShortcuts=(Q.passPlanShortcuts or 0)+1
 local holding=false
 if frame.eta and frame.eta>J.GoalMarginSeconds then
  frame.passCoverageSamples=KE(frame,J.PredictionHorizon)
  local hold=mE(frame,frame.passCoverageSamples)
  if hold and hold.contact.time<=J.ClaimHoldSeconds then R(frame);holding=true end
 end
 if not holding and not keeperPassCover(frame,dt)then
  if Q.lastFrame==frame then
   Q.allowPositioning=frame.legit or a[5].KeeperPositionMode~='Incoming Shots'
   m(frame,dt)
  end
 end
 -- Retain the original computation-cost throttle on this shorter planner path.
 local finished=os.clock()
 if Q.lastFrame then
  Q.nextPlanAt=math.max(Q.nextPlanAt,finished+math.max(0,finished-frame.readClock)*J.PlannerCostRatio)
 end
 return true
end
local function p(y,q,T,B)local M=Z(y);if M then if not(P(M,T))then return nil;end;else return nil;end;local C=U(T-y.goal.Position);T=C:Dot(y.forward);if T<=r(y,y.forward)+J.RushOutGap then return nil;elseif T>J.RushOutDepth then return nil;elseif U(B):Dot(y.forward)>J.RushOutRetreat then return nil;end;for U,Z in a[8]:GetPlayers()do U=Z.Character;if Z~=a[3]then if U then if U~=q then if U.Parent then if n(Z,U)then B=E.Motion.GetPosition(U);if W(B)then if P(M,B)then if(B-y.goal.Position):Dot(y.forward)<T+J.RushOutLane then return nil;end;end;end;end;end;end;end;end;end;local U,q,T,Z=M.CFrame:PointToObjectSpace(y.goal.Position+C.Unit*(C.Magnitude-J.RushOutGap)),math.max(0,M.Size.X*0.5-J.RushOutZoneMargin),math.max(0,M.Size.Z*0.5-J.RushOutZoneMargin),M.CFrame;B=f[40](Vector3.new(math.clamp(U.X,-q,q),U.Y,math.clamp(U.Z,-T,T)));return Z:PointToWorldSpace(f:ce(B));end;local function U(y,q,T,B,M)local C=B.phase=="VOLLEY";local Z=C and B.state.VolleyUserId or B.owner;if B.phase~="OWNED"and not C then return nil;elseif j(Z)then if Z==a[3].UserId then return nil;end;else return nil;end;local j=E.Actors.GetByUserId(Z);local P=j and E.Actors.GetCharacter(j);local F=P and(P:FindFirstChildOfClass("Humanoid"));if F then if F.Health<=0 then return nil;elseif not(n(j,P))then return nil;end;else return nil;end;j=E.Motion.GetPosition(P);local n,t=C and j or E.Renderer.GetPosition(),E.Motion.GetVelocity(P);if W(n)then if W(j)then if W(t)then if(n-j).Magnitude>7 then return nil;end;else return nil;end;else return nil;end;else return nil;end;j=q.Position-M.goal.Position;local W=j:Dot(M.forward);if W<-1 then return nil;elseif W>J.CoverageRange then return nil;elseif math.abs(j:Dot(M.right))>r(M)+22 then return nil;end;j=a[5].KeeperRushOut and not C and p(M,P,n,t)or nil;W=j or(a[5].KeeperPreShotCoverage and z(M,n,t)or nil);if not W then return nil;end;return{isCoverage=true,character=y,root=q,humanoid=T,context=M,target=P,targetHumanoid=F,owner=Z,ballId=B.ballId,phase=B.phase,coverageTarget=W,rushOut=j~=nil,state={Position=n},flightKey=C and B.flightKey or Z,readClock=os.clock(),goalFrame=M.goal.CFrame};end;local function z(j,W,p,y,q,T)local B=a[5].KeeperPreShotCoverage or a[5].KeeperRushOut;if(not B or not keeperCoverageReady())or not a[5].KeeperAutoPosition or Q.jump or Q.controller or not E.Controllers.IsLanded(j,p)then Q.coverageFrame=nil;Q.allowPositioning=false;o(true);return false;end;if a[5].KeeperManualFirst then if H()then Q.manualUntil=os.clock()+J.ManualReleaseGrace;Q.coverageFrame=nil;Q.allowPositioning=false;o(false);return false;end;end;local H,M,C,r=Q.coverageFrame,os.clock(),y.phase=="VOLLEY"and y.state.VolleyUserId or y.owner,y.flightKey or y.owner;if(if H then M>=Q.coverageNextAt else not H)or H.owner~=C or H.phase~=y.phase or r~=H.flightKey or H.root~=W or H.context.goal~=q.goal or H.goalFrame~=q.goal.CFrame then H=U(j,W,p,y,q);Q.coverageFrame=H;Q.coverageNextAt=M+1/J.CoverageUpdateHz;else end;if(if H then M-H.readClock>J.CachedFrameMaxAge else not H)or not H.target.Parent or H.targetHumanoid.Health<=0 then Q.allowPositioning=false;o(true);return false;end;q=G();B=q.phase=="VOLLEY"and q.state.VolleyUserId or q.owner;if q.phase~=H.phase then i(true);return false;elseif B~=H.owner then i(true);return false;elseif q.ballId~=H.ballId then i(true);return false;elseif(q.flightKey or q.owner)~=H.flightKey then i(true);return false;end;Q.allowPositioning=true;m(H,T);return true;end;local function U(j,W,p,H,y)local q=Q.centreFrame;if q then else q={state={},flightKey="centre"};Q.centreFrame=q;end;q.character=j;q.root=W;q.humanoid=p;q.context=H;q.readClock=os.clock();Q.allowPositioning=true;m(q,y);end;local function j(W)local p=Q.legitRead;if p then if p.userId~=W then local H={userId=W};Q.legitRead=H;p=H;else end;else local H={userId=W};Q.legitRead=H;p=H;end;local H=a[9]("Client.Gameplay.Actions.TackleEffects");if H then if type(H.GetObservedChargeFill)~="function"then return;end;else return;end;local y,q=pcall(H.GetObservedChargeFill,W);if y then if q==nil then return;end;else return;end;q=os.clock();if p.seenAt then if q-p.seenAt>J.LegitReadFreshSeconds then p.since=q;end;else p.since=q;end;p.seenAt=q;end;local function W(p)local H=Q.legitShot;if if H then H.flightKey~=p.flightKey else not H then local y=p.sourceTrajectory.flightStartedAt;local q,T=y and math.clamp(p.at-p.lead-y,0,1)or 0,Q.legitRead;local y,B=T~=nil and T.userId==p.lastKickerUserId and T.since~=nil and p.readClock-T.seenAt<=J.LegitReadFreshSeconds and T.seenAt-T.since>=J.LegitReadSeconds,a[5].LegitReactionMs/1000;T=math.max(0,B-J.LegitFloorSlider)*0.5+(y and J.LegitReadFloor+math.random()*J.LegitReadFloorSpread or J.LegitBlindFloor+math.random()*J.LegitBlindFloorSpread);H={flightKey=p.flightKey,urgentAt=p.readClock+T,readyAt=p.readClock+math.max(T,B*(0.85+math.random()*0.25)-q),commit=J.LegitCommitSeconds+math.random()*J.LegitCommitSpread};Q.legitShot=H;else end;local y=os.clock();if y>=H.readyAt then p.legitCommit=H.commit;return true;end;if y>=H.urgentAt then p.legitCommit=0;return true;end;Q.nextPlanAt=math.min(Q.nextPlanAt,H.urgentAt);return false;end;local function p(H)O();I();local y=a[3].Character;local q,T=y and(y:FindFirstChildOfClass("Humanoid")),y and(y:FindFirstChild("HumanoidRootPart"));if(if T then not q else not T)or q.Health<=0 then if N()then L(false);end;return;end;if y~=Q.lastChar then if N()then L(false);else i(false);end;Q.jump=nil;Q.pending=nil;Q.currentContext=nil;Q.lastChar=y;Q.ballPhase=nil;Q.rushFailed=nil;Q.coverageFailed=nil;end;if not(E.Match.IsGoalkeeperCharacter(y))then if N()then L(true);end;return;end;Q.wasKeeper=true;local I=X();if I then Q.nativeRepeatUntil=I+E.Dive.Constants.RepeatDelaySeconds;end;I=x(y,T,q);if c(nil)then u();end;if os.clock()<Q.manualActionUntil then i(false);return;end;local x=G();local G=x.flightKey or x.owner;if x.phase~=Q.ballPhase or x.ballId~=Q.ballId or G~=Q.ballFlight then i(true);Q.ballPhase,Q.ballId=x.phase,x.ballId;Q.ballFlight=G;end;
if x.phase=="OWNED" and x.owner==a[3].UserId then
 local lease=Q.motionLease;
 if lease and not lease.closed and lease.ballId==x.ballId and lease.character==y then ownedRecovery.Caught(lease,os.clock());end;
 i(true);u();Q.currentContext=nil;Q.ownedBallSkips=(Q.ownedBallSkips or 0)+1;
 return;
end;
G=w(T,x.state);if not G then i(true);u();Q.currentContext=nil;return;end;if Q.currentContext and(Q.currentContext.goal~=G.goal or Q.currentContext.team~=G.team)then i(true);u();end;Q.currentContext=G;if c(x)then
 if u()then Q.cancelledStaleJump=(Q.cancelledStaleJump or 0)+1;Q.lastJumpCancellation="flight or action changed";end;
 i(true);
end;if I then if Q.jump then Q.allowPositioning=false;return;end;end;if Q.controller then Q.allowPositioning=false;o(false);return;end;if V(y,T)then i(false);return;end;if S:GetFocusedTextBox()then i(true);return;end;if x.phase~="MOVEMENT"then Q.lastFrame=nil;I=a[5].KeeperStyle=="Legit"and(x.phase=="VOLLEY"or x.phase=="OWNED"and not a[5].KeeperCloseRush);if I then if x.owner~=a[3].UserId then local c=x.owner or x.state.VolleyUserId;if type(c)=="number"then j(c);end;U(y,T,q,G,H);return;end;end;if x.phase=="OWNED"then local c,U=pcall(s,y,T,q,x);if c then if U then Q.coverageFrame=nil;return;end;else Q.rushFailed=true;Q.rushRetryAt=os.clock()+1;Q.rushErrors=(Q.rushErrors or 0)+1;Q.lastRushError=tostring(U):sub(1,350);end;end;if x.phase=="OWNED"or x.phase=="VOLLEY"then local s,c=pcall(z,y,T,q,x,G,H);if s then if c then return;end;else keeperCoverageError(c);i(true);end;else i(true);end;Q.allowPositioning=false;o(true);return;end;I=Q.lastFrame;if I and(I.flightKey~=x.flightKey or I.world~=x.world or I.root~=T)then i(true);I=nil;else end;if I and l(I,x)then Q.correctedTrajectoryPlans=(Q.correctedTrajectoryPlans or 0)+1;Q.lockThreat=nil;i(true);I=nil;end;if os.clock()<Q.nextPlanAt then if Q.allowPositioning then if I then if not keeperPassCover(I,H)and Q.lastFrame==I then m(I,H);end;end;end;return;end;x=k(y,T,q);Q.lastFrame=x;if not x then i(true);return;end;Q.currentContext=x.context;x.plannerAnchor=os.clock();Q.nextPlanAt=A(x);if keeperPlanPassCoverage(x,H)then return;end;T=x.eta;if if T then x.eta<=0 else not T then if keeperPassCover(x,H)then return;end;Q.allowPositioning=x.legit or a[5].KeeperPositionMode~="Incoming Shots";m(x,H);return;end;if x.eta>J.PredictionHorizon then if not(x.loose)then if not(x.intercept)then Q.allowPositioning=true;m(x,H);return;end;end;end;if x.legit then if not(W(x))then Q.allowPositioning=false;o(true);return;end;end;Q.allowPositioning=false;T=if x.loose then(EE(x))else(d(x));D(x,T);q=os.clock();Q.nextPlanAt=math.max(A(x),q+(q-x.readClock)*J.PlannerCostRatio);if T and T.kind=="HOLD"then R(x);elseif if T then os.clock()<Q.nextActionAt else not T then if keeperPassCover(x,H)then return;end;Q.allowPositioning=true;m(x,H);elseif T.kind=="JUMP"then v(x,T);elseif T.kind=="JUMP_DIVE"then v(x,T);elseif T.delay>0 then Q.nextPlanAt=math.min(Q.nextPlanAt,x.readClock+T.delay);Q.allowPositioning=true;m(x,H);else if not e(x,T)then keeperPassCover(x,H);end;end;end;local function d(v,x)if v.UserInputType==Enum.UserInputType.Touch then Q.touches[v]=true;end;if x then return;elseif not(Q.wasKeeper)then return;end;for s,R in Y,nil,nil do x,s=pcall(E.Keybinds.Matches,R,v);if x then if s then Q.manualActionUntil=os.clock()+0.3;Q.allowPositioning=false;o(false);return;end;end;end;end;local function Y()if Q.connected then return true;end;if Q.unavailable then
 if os.clock()<(Q.connectRetryAt or 0)then return false;end;
 Q.unavailable=nil;
end;
Q.connectAttempts=(Q.connectAttempts or 0)+1;
local v=a[10]:FindFirstChild("Remotes");local x=v and(v:FindFirstChild("Ball"));local s,R=x and(x:FindFirstChild("State")),x and(x:FindFirstChild("Tackle"));for c,m in K,nil,nil do E[c]=a[9](m);s=if E[c]then s else nil;end;if s then if not(R)then Q.unavailable=true;Q.connectRetryAt=os.clock()+1;return false;end;else Q.unavailable=true;Q.connectRetryAt=os.clock()+1;return false;end;local flightRulesSignal=E.Physics.FlightRulesChanged;Q.connected=true;local K,c,m={},S.InputBegan:Connect(d),function(d)if d.KeyCode==Enum.KeyCode.Thumbstick1 then Q.stick=Vector2.new(d.Position.X,d.Position.Y);end;end;x,v=S.InputChanged:Connect(m),function(d)Q.touches[d]=nil;if d.KeyCode==Enum.KeyCode.Thumbstick1 then Q.stick=Vector2.zero;end;end;local d,E=S.InputEnded:Connect(v),function()Q.focused,Q.stick=false,Vector2.zero;table.clear(Q.touches);end;m,v=S.WindowFocusReleased:Connect(E),function()Q.focused=true;Q.manualUntil=os.clock()+J.ManualReleaseGrace;Q.nextPlanAt=0;end;local G,U=S.WindowFocused:Connect(v),function(S)a[11](_,S);end;v,E=s.OnClientEvent:Connect(U),function(S)a[11](g,S);end;f:te(K,0,c,x,d,m,G,v,R.OnClientEvent:Connect(E));
if flightRulesSignal then
 table.insert(K,flightRulesSignal:Connect(function()
  Q.flightRulesRevision=(Q.flightRulesRevision or 0)+1
  Q.lockThreat=nil;i(true)
 end))
end
Q.connections=K;return true;end;local function f(K)if Q.busy then return;elseif os.clock()<Q.retryAt then return;elseif not(Y())then return;end;if Q.failed then if N()then a[11](L,true);end;return;end;Q.busy=true;local S=a[12]and a[13]and a[13]();if S then a[12](2);end;local keeperStarted=os.clock();local _,keeperError=pcall(p,K);
local keeperCost=math.max(0,(os.clock()-keeperStarted)*1000);
Q.profileFrames=(Q.profileFrames or 0)+1;
Q.profileTotalMs=(Q.profileTotalMs or 0)+keeperCost;
Q.profilePeakMs=math.max(Q.profilePeakMs or 0,keeperCost);
Q.profileLastMs=keeperCost;
if keeperCost>=8 then Q.profileSlowFrames=(Q.profileSlowFrames or 0)+1;end;
if not _ then Q.totalRuntimeErrors=(Q.totalRuntimeErrors or 0)+1;Q.lastError=tostring(keeperError):sub(1,350);end;if S then a[12](S);end;Q.busy=false;if _ then Q.failures=0;Q.retryAt=0;return;end;Q.failures=Q.failures+1;Q.retryAt=os.clock()+J.RuntimeErrorRetrySeconds;a[11](L,true);if Q.failures>=J.RuntimeErrorLimit then Q.failed=true;end;end;local function K()for S,S in Q.connections,nil,nil do S:Disconnect();end;table.clear(Q.connections);if Q.connected then a[11](L,true);end;Q.connected=nil;Q.failed=nil;Q.rushFailed=nil;Q.coverageFailed=nil;Q.failures=0;Q.retryAt=0;Q.focused,Q.stick=true,Vector2.zero;table.clear(Q.touches);end;local function S()Q.unavailable=nil;Q.connectRetryAt=0;Q.rushFailed=nil;Q.coverageFailed=nil;if Q.connected then a[11](i,true);end;end;return f,K,S,Q;end;end;end
local services={ [40]=table.pack, [49]=table.move, [104]=table.unpack }
services.te=function(V,o,s,...)local X=V[40](...);V[49](X,1,X.n,s+1,o);end
services.ce=function(V,o)return V[104](o,1,o.n);end
return function(context)
    local initializer=factory(services)(context,nil,nil)
    local step,stop,refresh,state=initializer()
    return {Step=step,Stop=stop,Refresh=refresh,State=state}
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
for _,path in {"Client.Gameplay.Actions.Dodge","Client.Gameplay.Actions.GoalkeeperDivePresentation","Client.Gameplay.Actions.SlideTackleInput","Client.Gameplay.Actions.TackleEffects","Client.Gameplay.ActorTeams","Client.Gameplay.Ball.Renderer","Client.Gameplay.KickoffFreeze","Client.Gameplay.Player.GoalkeeperRole","Client.Gameplay.Player.Movement","Client.Gameplay.PracticeSession","Client.Gameplay.Replay.GoalReplay","Client.Player.CharacterMotionSmoothing","Modules.Actions.ActionCommands","Modules.Actions.ActionLocks","Modules.Actions.ActionMotion","Modules.Actions.ActionRemoteProtocol","Modules.Actions.Dodge","Modules.Actions.GoalkeeperActions","Modules.Actions.GoalkeeperDive","Modules.Actions.GoalkeeperDiveAssist","Modules.Actions.RainbowFlick","Modules.Ball.Physics","Modules.Ball.VolleyLockOn","Modules.Characters.Actors","Modules.Characters.CharacterControllers","Modules.Characters.CharacterMotion","Modules.Characters.CombatHitboxes","Modules.Characters.Grounding","Modules.Characters.Ragdoll","Modules.Gameplay.GoalkeeperPrediction","Modules.Gameplay.HitboxSettings","Modules.Gameplay.Keybinds","Modules.Gameplay.MatchSettings"} do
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
local previous=env.KaliRecoveredKeeper
local savedKeeperSettings=previous and table.clone(previous.Settings)or vikiPreviousKeeper
if previous and type(previous.Destroy)=='function' then previous.Destroy() end
-- These are adapter defaults, not a claim to recover the original UI preset.
local settings={
    AutoGoalkeeper=true,KeeperStyle='Blatant',KeeperPositionMode='Incoming Shots',
    KeeperMissMargin=1,LegitReactionMs=140,AutoTackleLead=100,
    KeeperFriendCheck=false,KeeperReactToMisses=false,KeeperDiveFilter='All',
    KeeperBackRecovery=true,KeeperTryEveryShot=false,KeeperHighBallJumps=true,
    KeeperJumpThenDive=true,KeeperAutoPosition=true,KeeperTrackBall=true,KeeperManualFirst=true,
    KeeperPreShotCoverage=true,KeeperCloseRush=false,KeeperRushOut=false,KeeperCloseRange=12,KeeperCarrierSilentAim=true,
    KeeperSaveReserveMs=45,KeeperLeadUnitsV9=false,
}
if savedKeeperSettings then for k,v in savedKeeperSettings do if type(settings[k])==type(v)then settings[k]=v end end end
-- The old hidden adapter default was in seconds despite a percent formula.
-- Other explicit lead values and all visible settings are retained.
if not settings.KeeperLeadUnitsV9 and settings.AutoTackleLead==.1 then settings.AutoTackleLead=100 end
settings.KeeperLeadUnitsV9=true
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
local nativeState
if type(getupvalues)=='function' then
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
   if now<(nativeState.manualUntil or 0)or nativeState.stick.Magnitude>.12 or next(nativeState.touches)~=nil then return nil,nil,'manual movement'end
   for _,key in {Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,Enum.KeyCode.Up,Enum.KeyCode.Down,Enum.KeyCode.Left,Enum.KeyCode.Right}do
    if uis:IsKeyDown(key)then return nil,nil,'manual movement'end
   end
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

local api={Settings=settings,Controller=controller,Errors=errors,Version='2026-11-30-r19-repeat-zero-catch-recovery'}
function api.Status()
    return {
        enabled=lifecycle.Running and settings.AutoGoalkeeper,destroyed=destroyed,steps=steps,
        movementInput=inputBridge.Status(),
        isKeeper=player.Character~=nil and match.IsGoalkeeperCharacter(player.Character),
        connected=nativeState and nativeState.connected or false,
        failed=nativeState and nativeState.failed or false,
        failures=nativeState and nativeState.failures or 0,
        lastError=nativeState and nativeState.lastError,
        lastDecision=nativeState and nativeState.lastDecision,
        closeAttempts=nativeState and nativeState.closeAttempts or 0,
        closeAccepted=nativeState and nativeState.closeAccepted or 0,
        closeErrors=nativeState and nativeState.closeErrors or 0,
        lastCloseReason=nativeState and nativeState.lastCloseReason,
        lastCloseError=nativeState and nativeState.lastCloseError,
        lastCloseReadAt=nativeState and nativeState.lastCloseReadAt,
        closeDistance=nativeState and nativeState.lastCloseDistance,
        closePredictedDistance=nativeState and nativeState.lastClosePredictedDistance,
        closeDisplayDelay=nativeState and nativeState.lastCloseDisplayDelay,
        closeLeadPercent=settings.AutoTackleLead,
        lastThreatEta=nativeState and nativeState.lastThreatEta,
        lastThreatReason=nativeState and nativeState.lastThreatReason,
        nearbyDives=nativeState and nativeState.nearbyDives or 0,nearbyPolicy='captured-native-planner',rejectedFlightDives=nativeState and nativeState.rejectedFlightDives or 0,lastFlightRejection=nativeState and nativeState.lastFlightRejection,
        emergencyDives=nativeState and nativeState.emergencyDives or 0,
        groundPickups=nativeState and nativeState.groundPickups or 0,
        lastPositionReason=nativeState and nativeState.lastPositionReason,
        walkFlightReadErrors=nativeState and nativeState.walkFlightReadErrors or 0,
        unavailable=nativeState and nativeState.unavailable or false,
        errors=#errors+(nativeState and nativeState.failures or 0),modules=33,phase=nativeState and nativeState.ballPhase,
        diveFilter=settings.KeeperDiveFilter,closeRush=settings.KeeperCloseRush,rushOut=settings.KeeperRushOut,
        saveReserveMode='custom',saveReserveMs=(type(settings.KeeperSaveReserveMs)=='number'and settings.KeeperSaveReserveMs==settings.KeeperSaveReserveMs and math.abs(settings.KeeperSaveReserveMs)<math.huge)and math.clamp(settings.KeeperSaveReserveMs,0,200)or 45,closeRangeStuds=settings.KeeperCloseRange,carrierSilentAim=settings.KeeperCarrierSilentAim,
        closeRadiusEntries=nativeState and nativeState.closeRadiusEntries or 0,lastCloseSilentAim=nativeState and nativeState.lastCloseSilentAim,
        goalThreatOnly=false,capturedOriginalFactory=false,capturedFactoryContactFix=true,closeCarrierRequiresNativeContact=true,
        trackBall=settings.KeeperTrackBall,autoPosition=settings.KeeperAutoPosition,walking=automation.keeperWalking~=nil,
        followFrames=nativeState and nativeState.followFrames or 0,
        cancelledStaleJump=nativeState and nativeState.cancelledStaleJump or 0,
        expiredLockThreats=nativeState and nativeState.expiredLockThreats or 0,
        nativeRuntimeErrors=nativeState and nativeState.totalRuntimeErrors or 0,
        nativeTimerSearches=nativeState and nativeState.diveClockSearches or 0,
        trajectoryCorrections=nativeState and nativeState.correctedTrajectoryPlans or 0,
        invalidTrajectoryReads=nativeState and nativeState.invalidTrajectoryReads or 0,
        flightRulesRevision=nativeState and nativeState.flightRulesRevision or 0,
        closeChecks=nativeState and nativeState.closeChecks or 0,
        closeNativeAttempts=nativeState and nativeState.closeAttempts or 0,
        closeNativeAccepted=nativeState and nativeState.closeAccepted or 0,
        closeReason=nativeState and nativeState.lastCloseReason,
        closeStalePlanRejects=nativeState and nativeState.closeStalePlanRejects or 0,
        closeContactRechecksRejected=nativeState and nativeState.closeContactRechecksRejected or 0,
        closeNativeRefusals=nativeState and nativeState.closeNativeRefusals or 0,
        finalFlightRejects=nativeState and nativeState.finalFlightRejects or 0,
        lastFinalFlightRejection=nativeState and nativeState.lastFinalFlightRejection,
        futureTrajectoryReads=nativeState and nativeState.futureTrajectoryReads or 0,
        passCoverChecks=nativeState and nativeState.passCoverChecks or 0,
        passCoverReason=nativeState and nativeState.lastPassCoverReason,
        passCoverOwner=nativeState and nativeState.lastPassCoverOwner,
        passCoverEta=nativeState and nativeState.lastPassCoverEta,
        uncertainPassRejects=nativeState and nativeState.uncertainPassRejects or 0,
        disabledPassInterceptions=nativeState and nativeState.disabledPassInterceptions or 0,
        passInterceptionMode='coverage only',
        freeFlightRequiresGoal=not settings.KeeperReactToMisses,
        nonGoalFlightActionsRejected=nativeState and nativeState.nonGoalFlightActionsRejected or 0,
        lastFlightActionRejection=nativeState and nativeState.lastFlightActionRejection,
        closeLockedOwner=nativeState and nativeState.lastCloseLockedOwner,
        closeBlocker=nativeState and nativeState.lastCloseBlocker,
        closeOtherActorRejects=nativeState and nativeState.closeOtherActorRejects or 0,

        coverageRecoveries=nativeState and nativeState.coverageRecoveries or 0,
        passPlanShortcuts=nativeState and nativeState.passPlanShortcuts or 0,


        rejectedReceiverOrder=nativeState and nativeState.rejectedReceiverOrder or 0,
        ownedBallSkips=nativeState and nativeState.ownedBallSkips or 0,
        connectAttempts=nativeState and nativeState.connectAttempts or 0,
        rushFailed=nativeState and nativeState.rushFailed or false,
        coverageFailed=nativeState and nativeState.coverageFailed or false,
        rushErrors=nativeState and nativeState.rushErrors or 0,
        coverageErrors=nativeState and nativeState.coverageErrors or 0,
        lastRushError=nativeState and nativeState.lastRushError,
        lastCoverageError=nativeState and nativeState.lastCoverageError,
        performance={frames=nativeState and nativeState.profileFrames or 0,
          totalMs=nativeState and nativeState.profileTotalMs or 0,
          peakMs=nativeState and nativeState.profilePeakMs or 0,
          lastMs=nativeState and nativeState.profileLastMs or 0,
          slowFrames=nativeState and nativeState.profileSlowFrames or 0},
    }
end
function api.RecoveryStatus()
 local state=controller.State;local lease=state and state.motionLease;local recovery=state and state.recovery;
 return{scriptRepeatMs=0,nativeRepeatSeconds=resolve('Modules.Actions.GoalkeeperDive').Constants.RepeatDelaySeconds,
  activeMotion=lease~=nil,recovery=recovery~=nil,caught=lease and lease.caughtAt~=nil or recovery and recovery.caughtAt~=nil,
  cleanupErrors=state and state.recoveryCleanupErrors or 0,cleanupRetries=state and state.recoveryCleanupRetries or 0,
  latchedCatches=state and state.latchedDiveCatches or 0,lastActionBlock=state and state.lastActionBlock,
  nextScriptAction=state and math.max(0,state.nextActionAt-os.clock())or 0,
  nativeRepeatRemaining=state and state.nativeRepeatUntil and math.max(0,state.nativeRepeatUntil-os.clock())or 0};
end
function api.ProbeCloseCarrier()
 if nativeState and nativeState.closeProbe then return nativeState.closeProbe()end
 return {reason='native controller not initialized',actionsSent=false}
end
function api.IsExecutingDive()return automation.keeperDiving==true or nativeState~=nil and nativeState.motionLease~=nil end
function api.SetEnabled(enabled)
    assert(not destroyed,'Controller was destroyed; run the script again')
    settings.AutoGoalkeeper=enabled==true
    if not settings.AutoGoalkeeper then inputBridge.Stop('disabled');controller.Stop() else controller.Refresh() end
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
 local p=env.ForbiddenPassAssist;return p and p.IsOffensiveBusy()or false
end
local betaComboPaused=false
connection=game:GetService('RunService').Heartbeat:Connect(function(dt)
    if not lifecycle.Running or not settings.AutoGoalkeeper then return end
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

if not getgenv().ForbiddenDiveAim or getgenv().ForbiddenDiveAim.Version~='2026-11-26-v32-dive-pass-priority' then
(function()
local createDirectionUpdater=(function()
-- Based on recovered native factory 32. Direct ball tracking requested by the user.
-- Context indices match the original factory. Names describe observed use.
-- The caller's context binding is not reconstructed here.
return function(context)
    local runtime = context[1]
    local options = context[2]
    local actionMotion = context[3]
    local world = context[4]
    local selectTarget = context[5]
    local movementScale = context[7]
    local directionMath = context[8]

    return function(diveState)
        local root = diveState.root
        local elapsed = os.clock() - diveState.started
        if not runtime.Running or not options.DiveAimbot or not root.Parent then
            return false
        end

        local sample = actionMotion.GetMotionSample(root)
        if not sample then
            return elapsed < 0.15
        end

        if sample.ElapsedSeconds >= actionMotion.Constants.HitboxCurveSeconds then
            return false
        end
        local basis = diveState.basis and diveState.basis()
        local camera = basis and {CFrame=basis}or world.CurrentCamera
        local target, lead = selectTarget(root.Position)
        if not camera or not target then
            return false
        end

        local predicted = target
        local displacement = (predicted - root.Position) * movementScale
        if displacement.Magnitude < diveState.ahead then
            return false
        end

        local direction = sample.Direction
        local choice = diveState.choice
        local forward = directionMath.GetFlatUnit(camera.CFrame.LookVector, direction)
        local right = Vector3.new(-forward.Z, 0, forward.X)
        local chosen = (forward * choice.Forward + right * choice.Right).Unit
        local angle = math.atan2(
            chosen.X * direction.Z - chosen.Z * direction.X,
            chosen:Dot(direction)
        )
        local adjusted = actionMotion.RotateFlatDirection(displacement.Unit, -angle)
        choice.Forward, choice.Right = adjusted:Dot(forward), adjusted:Dot(right)
        return true
    end
end

end)()
local createOriginalDiveCore=(function()
-- Fresh Premium Dive native algorithms, captured 2026-11-25.
local N={}
N[116]=(function()
-- Extracted original native helper 116; caller context bindings are not reconstructed.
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
    return function(arg1)
        local c,m=arg1.root,os.clock()-arg1.started;
        if upvalue1.Running then 
            if upvalue2.DiveAimbot then 
                if c.Parent then 
                    if m>upvalue3.SaveWindowSeconds then 
                        return false;end;
                else 
                    return false;end;
            else 
                return false;end;
        else 
            return false;end;
        local a=upvalue4.GetMotionSample(c);
        if not(a)then 
            return m<0.15;end;
        m=upvalue5.CurrentCamera;
        if not m then 
            return false;end;
        if not(upvalue6(arg1,c,a,upvalue7(),0.03))then 
            return true;end;
        local K,S,Y=arg1.plan,a.Direction,arg1.choice;
        local d,v,J=upvalue8(K,c,S,0.2617993877991494,0.01);
        if not(J)then 
            a,arg1=upvalue9(K,S.X,S.Z);
            if v>=a-0.004 then 
                return true;end;
            if a<10 then 
                if arg1<2.99 then 
                    if a-v<0.15 then 
                        local x,x=upvalue9(K,d.X,d.Z);
                        if x<=arg1+0.01 then 
                            return true;end;end;end;end;end;
        v=upvalue10.GetFlatUnit(m.CFrame.LookVector,S);
        m=Vector3.new(-v.Z,0,v.X);
        arg1=(v*Y.Forward+m*Y.Right).Unit;
        J=math.atan2(arg1.X*S.Z-arg1.Z*S.X,arg1:Dot(S));
        a=upvalue4.RotateFlatDirection(d,-J);
        Y.Forward,Y.Right=a:Dot(v),a:Dot(m);
        return true;
    end;
end

end)()
N[64]=(function()
-- Extracted original native helper 64; caller context bindings are not reconstructed.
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
        local N,g,z,j=upvalue1();
        if not(N)then 
            return false;end;
        local a,W,p,H,y,o,i=arg1.plan,arg3 and arg3.ElapsedSeconds or 0,arg3 and arg3.WarpedSeconds or 0,arg3 and arg3.TravelScale or 1,arg3 and arg3.Distance or arg1.distance,arg3 and arg3.VerticalVelocity or upvalue2.InitialVerticalVelocity,arg3 and arg3.Gravity or upvalue2.GravityStudsPerSecondSquared;
        local X,q,T,I=upvalue3.GetTravel(p,y),math.max(0,upvalue2.DurationSeconds-W),math.floor((upvalue2.SaveWindowSeconds-W)/arg5)+1,math.floor((upvalue2.HitboxCurveSeconds-W)/arg5)+1;
        if T<1 then 
            return false;end;
        local K,B=arg2.Position,arg3==nil;
        for Q=1,T,1 do 
            W=(Q-1)*arg5;
            a.trav[Q]=upvalue3.GetTravel(p+math.min(W,q)*H,y)-X;
            a.ys[Q]=math.max(arg1.standY,K.Y+o*W+0.5*i*W*W);
            a.lift[Q]=B and upvalue4[4][upvalue4[6]].lift*W/(1+0.5*upvalue4[4][upvalue4[6]].liftGravity*W*W)or 0;end;
        a.n,a.step,a.ox,a.oz=T,arg5,K.X,K.Z;
        a.count=0;
        a.wait=false;
        if N=="carrier"then 
            return upvalue5(arg1,a,g,I);end;
        if N=="locked"then 
            p,W=upvalue6(z.VolleyArriveAt)and math.max(z.VolleyArriveAt,arg4)or arg4,upvalue7("Modules.Ball.VolleyLockOn");
            H,arg2=pcall(W.GetLockedPosition,z,j,g,p);
            arg2=if H then if typeof(arg2)~="Vector3"then upvalue8(g)else arg2 else(upvalue8(g));
            i,o=-math.huge,-math.huge;
            return upvalue9(arg1,a,g,p,arg2,i,nil,o,I,arg4,1,1);end;
        K=upvalue10(arg1.samples,z,j,arg4,(T-1)*arg5+arg1.lead+0.02,arg1.goal);
        if arg1.threatKey~=K.key or arg4-arg1.threatChecked>=0.05 then 
            g,o,arg5,p=upvalue11(z,j,arg4);
            arg1.threatChecked=arg4;
            if g then 
                arg1.threatKey,arg1.threatAt=K.key,arg4+g;
                arg1.striker=o;
                arg1.laterAt=arg5 and arg4+arg5;
                arg1.later=p;elseif arg1.threatKey~=K.key then 
                arg1.threatKey=K.key;
                arg1.threatAt=nil;
                arg1.striker=nil;
                arg1.laterAt=nil;
                arg1.later=nil;
            end;end;
        o,T,N,j=arg1.threatAt,arg1.striker,arg1.laterAt,arg1.later;
        if N then 
            if o then 
                if o<=arg4 then 
                    q=nil;
                    o,T,N=N,j,q;
                else end;
            else end;
        else end;
        if o then 
            if o>arg4 then 
                if T then 
                    if T.Parent then 
                        if not(N and N>o+0.1 and j and j~=T and j.Parent)then 
                            B,g,q=upvalue12(K,o),o-0.3,-math.huge;
                            return upvalue9(arg1,a,T,o,B,g,K,q,I,arg4,1,1);end;
                        i,arg5,X,W=upvalue9(arg1,a,T,o,upvalue12(K,o),o-0.3,K,-math.huge,I,arg4,0.5,2),upvalue12(K,N),N-0.3,o-0.3;
                        if i then 
                            return true;elseif upvalue9(arg1,a,j,N,arg5,X,K,W,I,arg4,0.5,3)then 
                            return true;
                        end;end;end;end;end;
        return upvalue13(arg1,a,K,arg4);
    end;
end

end)()
N[31]=(function()
-- Extracted original native helper 31; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    return function(arg1,arg2,arg3)
        local _,Y,d,v,x,s,R,c,m,J,E,Q,G,U=upvalue1[4][upvalue1[6]],-arg3,arg1.ox,arg1.oz,arg1.trav,arg1.ys,arg1.lift,arg1.targets,arg1.count,arg1.step,arg1.caps,arg1.got,arg1.held,math.huge;
        for a=1,m,1 do 
            G[a]=false;end;
        Q[1]=0;
        Q[2]=0;
        Q[3]=0;
        local a,N,g=0,0,0;
        for z=1,arg1.n,1 do 
            local f=x[z];
            local x,j,W=d+arg2*f,v+arg3*f,s[z];
            local d,v=0,0;
            for s=1,m,1 do 
                f=c[s];
                local c=f.points[z];
                if c then 
                    if G[s]then 
                    else 
                        local m,p;
                        if f.tackle then 
                            local H,y=c.X-(x+arg2*_.tackleAhead),c.Z-(j+arg3*_.tackleAhead);
                            local o=math.max(math.abs(H*arg2+y*arg3)/_.tackleZ,math.abs(H*Y+y*arg2)/_.tackleX,math.abs(c.Y-W-_.tackleDrop)/_.tackleY);
                            m,p=o<=1,1-o;
                            U=if m then U else math.min(U,o-1);
                        else 
                            local H,y=c.X-x,c.Z-j;
                            local x,j=(H*arg2+y*arg3)/_.saveZ,(H*Y+y*arg2)/_.saveX;
                            y,H=math.sqrt(x*x+j*j),c.Y-W-_.saveDrop;
                            x=(H>0 and H-_.saveY-R[z]or-H-_.saveY)/_.saveY;
                            m,p=y<=1 and x<=0,1-y;
                            U=if m then U else math.min(U,math.max(y-1,0)+math.max(x,0)*0.5);end;
                        if m then 
                            G[s]=true;
                            local K=f.group;
                            local S=math.min(f.weight,E[K]-Q[K]);
                            if S>0 then 
                                Q[K]=Q[K]+S;
                                d+=S;
                            else end;
                            K=math.max(v,p);
                            v=K;
                        else end;end;
                else end;end;
            if d>0 then 
                a=math.min(3,a+d);
                if a>=3 then 
                    N,g=z,v;
                    break;end;
                N,g=z,v;
            else end;end;
        if a<=0 then 
            return 10+U,0;end;
        return 3-a+(N-1)*J-0.05*g,a;
    end;
end

end)()
N[59]=(function()
-- Extracted original native helper 59; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    return function(arg1,arg2,arg3,arg4,arg5,arg6,arg7,arg8,arg9,arg10,arg11,arg12)
        local g=upvalue1(arg3);
        if g then 
            if typeof(arg5)~="Vector3"then 
                return false;end;
        else 
            return false;end;
        local a,z,j,W=upvalue2(arg3)*upvalue3,upvalue4(arg3),g+Vector3.new(0,upvalue5[4][upvalue5[6]].body,0),upvalue6(arg2,true,3*arg11,arg12);
        for K=1,arg2.n,1 do 
            arg3=arg10+(K-1)*arg2.step+arg1.lead;
            W[K]=K<=arg9 and arg3>=arg6 and arg3<arg4 and j+a*math.clamp(arg3-arg10+z,0,arg4-arg10+z)or false;end;
        if arg7 then 
            j=arg8==-math.huge;
            W,arg9=upvalue6(arg2,false,j and 3 or 3*arg11,j and 1 or arg12),arg2.n;
            for K=1,arg9,1 do 
                a=arg10+(K-1)*arg2.step+arg1.lead;
                W[K]=a>=arg8 and a<arg4-0.3 and a<arg7.crossing and upvalue7(arg7,a)or false;end;end;
        a=arg1.goal;
        for K=-1,1,1 do 
            g=a and(a.mouth+a.side*(K*0.7)-arg5)*upvalue3;
            arg8=g and g.Magnitude or 0;
            if arg8>0.01 then 
                arg9,z=g.Unit,upvalue6(arg2,false,arg11,arg12);
                for a=1,arg2.n,1 do 
                    j=arg10+(a-1)*arg2.step+arg1.lead;
                    arg6=100*(j-arg4);
                    if j>=arg4 then 
                        if arg6<=arg8 then 
                            W=arg5+arg9*arg6;
                            z[a]=Vector3.new(W.X,arg5.Y+(arg1.standY-arg5.Y)*arg6/arg8,W.Z);
                        else 
                            z[a]=false;end;
                    else 
                        z[a]=false;end;end;end;end;
        return true;
    end;
end

end)()
N[76]=(function()
-- Extracted original native helper 76; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function(arg1,arg2,arg3,arg4)
        local d,v=upvalue1(arg2,false,3,1),arg2.n;
        for a=1,v,1 do 
            local v=arg4+(a-1)*arg2.step+arg1.lead;
            d[a]=v<arg3.crossing and upvalue2(arg3,v)or false;end;
        return true;
    end;
end

end)()
N[41]=(function()
-- Extracted original native helper 41; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function(arg1,arg2)
        local _,Y=upvalue1[4][upvalue1[6]],arg1.n;
        for a=1,Y,1 do 
            local Y,d,v=arg1.count;
            for x=1,Y,1 do 
                local Y=arg1.targets[x];
                x=Y.points[a];
                local s=x and(if d then Y.weight>d else not d);
                if s then 
                    local s=x.Y-arg1.ys[a]-_.saveDrop;
                    if((x-arg2)*upvalue2).Magnitude<=arg1.trav[a]+(Y.tackle and _.tackleAhead or _.saveZ*0.5)then 
                        if Y.tackle then 
                            local K=Y.weight;
                            d,v=K,x;
                        else 
                            if s<=_.saveY+arg1.lift[a]then 
                                if s>=-_.saveY then 
                                    local f=Y.weight;
                                    d,v=f,x;
                                else end;
                            else end;end;
                    else end;
                else end;end;
            if v then 
                return v;end;end;
        return nil;
    end;
end

end)()
N[94]=(function()
-- Extracted original native helper 94; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    local upvalue3=context[3];
    local upvalue4=context[4];
    local upvalue5=context[5];
    local upvalue6=context[6];
    local upvalue7=context[7];
    return function(arg1,arg2,arg3)
        local R,c=pcall(upvalue1("Client.Gameplay.Ball.Renderer").GetTargetPosition,nil,arg1.root.Position);
        if R then 
            if typeof(c)~="Vector3"then 
                return false;end;
        else 
            return false;end;
        local a,m,J=upvalue2(arg3)*upvalue3,upvalue4(arg3)*upvalue5.AutoTackleLead/100,arg1.goal;
        arg3=J and(J.mouth-c)*upvalue3;
        J,R=arg3 and arg3.Magnitude>0.01 and arg3.Unit*(upvalue6[4][upvalue6[6]].saveX*0.5)or Vector3.zero,upvalue7(arg2,false,3,1);
        for K=1,arg2.n,1 do 
            R[K]=c+J+a*math.min((K-1)*arg2.step+arg1.lead+m,0.35);end;
        arg2.wait=true;
        return true;
    end;
end

end)()
N[37]=(function()
-- Extracted original native helper 37; caller context bindings are not reconstructed.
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
        local J=upvalue1(arg3);
        if not(J)then 
            return false;end;
        local a=upvalue2("Modules.Actions.Dodge");
        local K,E=pcall(a and a.IsDribbling,arg3);
        if K and E then 
            return upvalue3(arg1,arg2,arg3);elseif arg4<1 then 
            return upvalue3(arg1,arg2,arg3);
        end;
        a,K,E=upvalue4(arg3)*upvalue5,upvalue6(arg3)*upvalue7.AutoTackleLead/100,arg1.goal;
        arg3=((E and E.mouth or arg1.root.Position)-J)*upvalue5;
        arg3=arg3.Magnitude>0.01 and arg3.Unit or Vector3.zero;
        E=arg3*a:Dot(arg3);
        local S,_=a-E,J+Vector3.new(0,upvalue8[4][upvalue8[6]].body,0);
        J=S.Magnitude>0.5 and 3 or 1;
        for Y=1,J,1 do 
            a,arg3=Y==1 and 1 or(Y==2 and-1 or 0),upvalue9(arg2,true,3/J,1);
            for d=1,arg2.n,1 do 
                if d<=arg4 then 
                    Y=(d-1)*arg2.step+arg1.lead+K;
                    arg3[d]=_+E*Y+S*(a*math.min(Y,0.35));
                else 
                    arg3[d]=false;end;end;end;
        return true;
    end;
end

end)()
N[97]=(function()
-- Extracted original native helper 97; caller context bindings are not reconstructed.
return function(context)
    return function(arg1,arg2)
        local K,S=arg1.points,(arg2-arg1.from)/0.02+1;
        arg2=math.floor(S);
        if arg2<1 then 
            return K[1];end;
        if arg2>=#K then 
            return K[#K];end;
        return K[arg2]:Lerp(K[arg2+1],S-arg2);
    end;
end

end)()
N[114]=(function()
-- Extracted original native helper 114; caller context bindings are not reconstructed.
return function(context)
    local upvalue1=context[1];
    local upvalue2=context[2];
    return function(arg1,arg2,arg3,arg4,arg5,arg6)
        local x,s,R=-arg3,math.huge,arg2;
        while x<=arg3+1.0E-6 do 
            local _=upvalue1.RotateFlatDirection(arg2,x);
            local a=upvalue2(arg1,_.X,_.Z)+arg6*math.acos(math.clamp(_:Dot(arg5),-1,1));
            if a<s then 
                s,R=a,_;
            else end;
            x=x+arg4;end;
        return R,s;
    end;
end

end)()
local F=(function()
-- Readable restructuring of the freshly captured Premium Dive VM functions.
-- Native contact/search/track factories are preserved separately without edits.
-- Each context follows the captured lexical slots; mutable cells stay shared.
local F={}
local flat=Vector3.new(1,0,1)
local function value(v)
 if type(v)=='table'and rawget(v,4)==v and rawget(v,6)then return v[v[6]]end
 return v
end
local function store(cell,v)cell[cell[6]]=v end

function F.Finite(_)
 return function(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
end
function F.Resolve(c)
 local cache,replicated=c[1],c[2]
 return function(path)
  if cache[path]~=nil then return cache[path]or nil end
  local object=replicated
  for segment in path:gmatch('[^%.]+')do
   object=object and object:FindFirstChild(segment)
   if not object then break end
  end
  local ok,result=pcall(require,object)
  cache[path]=ok and type(result)=='table'and result or false
  return cache[path]or nil
 end
end
function F.Clock(c)
 return function()
  local m=c[1]('Client.Player.CharacterMotionSmoothing')
  local ok,t=pcall(m and m.GetSmoothedServerTime)
  if ok and c[2](t)then return t end
  return c[3]:GetServerTimeNow()
 end
end
function F.Position(c)
 return function(model)
  local m=c[1]('Modules.Characters.CharacterMotion')
  if m then local ok,p=pcall(m.GetPosition,model);if ok and typeof(p)=='Vector3'then return p end end
  local root=model:FindFirstChild('HumanoidRootPart')
  return root and root.Position or nil
 end
end
function F.Velocity(c)
 return function(model)
  local m=c[1]('Modules.Characters.CharacterMotion')
  if m then local ok,v=pcall(m.GetVelocity,model);if ok and typeof(v)=='Vector3'then return v end end
  local root=model:FindFirstChild('HumanoidRootPart')
  return root and root.AssemblyLinearVelocity or Vector3.zero
 end
end
function F.DisplayDelay(c)
 return function(model)
  local m=c[1]('Modules.Characters.CharacterMotion')
  local ok,n=pcall(m and m.GetDisplayDelaySeconds,model)
  return ok and type(n)=='number'and n or 0
 end
end
function F.OwnCharacter(c)return function()return c[1].Character end end
function F.LocalRoot(c)
 return function()local model=c[1]();return model and model:FindFirstChild('HumanoidRootPart')or nil end
end
function F.OwnTeam(c)
 return function()
  local model=c[1]();local teams=model and c[2]('Client.Gameplay.ActorTeams')
  if teams then local ok,t=pcall(teams.GetCharacterTeamName,model);if ok and t then return t end end
  return nil
 end
end
function F.Actors(c)
 return function()
  local folder=c[1]:FindFirstChild('Characters')
  local result={}
  for _,name in {'Players','NPCs'}do
   local group=folder and folder:FindFirstChild(name)
   if group then for _,model in group:GetChildren()do if model:IsA('Model')then result[#result+1]=model end end end
  end
  return result
 end
end
function F.ActorForUser(c)
 return function(userId)
  local actors=c[1]('Modules.Characters.Actors')
  if not actors or type(userId)~='number'then return nil end
  local ok,actor=pcall(actors.GetByUserId,userId)
  if ok and actor~=nil then
   local good,model=pcall(actors.GetCharacter,actor)
   if good and typeof(model)=='Instance'then return model or nil end
  end
  return nil
 end
end
function F.Eligible(c)
 return function(model)
  local practice=c[1]('Client.Gameplay.PracticeSession')
  local ok,active=pcall(practice and practice.IsActive)
  if ok and active then return true end
  local teams=c[1]('Client.Gameplay.ActorTeams');local mine=c[3]()
  local good,theirs=pcall(teams and teams.GetCharacterTeamName,model)
  return mine~=nil and good and theirs~=nil and theirs~=mine
 end
end
function F.ReadPhase(c)
 return function()
  local renderer=c[1]('Client.Gameplay.Ball.Renderer')
  if not renderer then return nil end
  local ok,owner=pcall(renderer.GetOwnedUserId)
  if ok and owner~=nil then
   if owner~=c[2].UserId then local model=c[3](owner);if model and c[4](model)then return'carrier',model end end
   return nil
  end
  local good,state,world=pcall(renderer.GetAuthoritativeMovementState)
  if not good or type(state)~='table'or world==nil then return nil end
  if state.VolleyUserId~=nil then
   if state.VolleyUserId~=c[2].UserId then
    local model=c[3](state.VolleyUserId);if model and c[4](model)then return'locked',model,state,world end
   end
   return nil
  end
  return'flight',nil,state,world
 end
end
function F.AddTrack(_)
 return function(plan,tackle,weight,group)
  local index=plan.count+1;local target=plan.targets[index]
  if not target then target={points={}};plan.targets[index]=target end
  target.tackle,target.weight,target.group=tackle,weight,group
  plan.count=index;return target.points
 end
end
function F.FlightSamples(c)
 return function(cache,state,world,now,horizon,goal)
  local key=state.FlightStartedAt or state.StartedAt
  local points=cache.points
  local signature=cache.signature
  local same=signature and signature.position==state.Position and signature.velocity==state.Velocity and signature.spin==state.Spin
   and signature.updated==state.UpdatedAt and signature.sequence==state.MovementSequence and signature.action==state.ActionId
   and signature.volley==state.VolleyUserId and signature.kicker==state.LastKickerUserId and signature.passType==state.LastPassType
   and signature.mode==state.Mode and signature.radius==state.Radius and signature.blockedGoal==state.BlockedGoalTeamName
  if same and cache.world==world and cache.state==state and cache.key==key and points and cache.from<=now
   and now+horizon<=cache.from+(#points-1)*0.02 then return cache end
  cache.points=c[1]('Modules.Ball.FlightSampling').Sample(state,world,now-0.02,(math.ceil(horizon/0.02)+1)*0.02,0.02)
  cache.signature={position=state.Position,velocity=state.Velocity,spin=state.Spin,updated=state.UpdatedAt,
   sequence=state.MovementSequence,action=state.ActionId,volley=state.VolleyUserId,kicker=state.LastKickerUserId,passType=state.LastPassType,
   mode=state.Mode,radius=state.Radius,blockedGoal=state.BlockedGoalTeamName}
  cache.world=world
  cache.state,cache.key,cache.from,cache.crossing=state,key,now,math.huge
  local prediction=c[1]('Modules.Gameplay.GoalkeeperPrediction')
  if goal and prediction then
   local ok,_,at=pcall(prediction.GetGoalCrossing,state,world,goal.part,now,horizon+0.5)
   if ok and c[3](at)then cache.crossing=at end
  end
  return cache
 end
end
function F.VolleyThreat(c)
 return function(state,world,now)
  local opportunity=c[1]('Modules.Ball.VolleyLockOn')
  local teams=c[1]('Client.Gameplay.ActorTeams')
  if not opportunity or type(opportunity.Evaluate)~='function'or not teams then return nil end
  local own=c[3]();local first,firstActor,later,laterActor
  for _,model in c[4]()do
   if model~=own and c[5](model)then
    local ok,team=pcall(teams.GetCharacterTeamName,model)
    local good,result=pcall(opportunity.Evaluate,state,world,model,now,nil,ok and team or nil)
    local at=good and type(result)=='table'and result.ApproachSeconds
    if c[6](at)and at>=0 then
     if not first or at<first then later,laterActor,first,firstActor=first,firstActor,at,model
     elseif not later or at<later then later,laterActor=at,model end
    end
   end
  end
  return first,firstActor,later,laterActor
 end
end
function F.Optimize(c)
 return function(plan,root,direction,step,penalty)
  local score=math.huge
  if not plan.wait then
   direction,score=c[1](plan,c[1](plan,direction,math.pi,step,direction,penalty),step*0.5,step*0.25,direction,penalty)
   if score<10 then return direction,score,false end
  end
  local contact=c[3](plan,root.Position)
  if contact then local delta=(contact-root.Position)*c[4];if delta.Magnitude>0.25 then return delta.Unit,score,true end end
  return direction,score,plan.wait
 end
end
function F.Tuning(c)
 return function()
  if value(c[1])then return value(c[1])end
  local settings=c[2]('Modules.Gameplay.HitboxSettings')
  local bodies=c[2]('Modules.Characters.CombatHitboxes')
  local physics=c[2]('Modules.Ball.Physics')
  local assist=c[2]('Modules.Actions.GoalkeeperDiveAssist')
  local air,tackle=settings.AirReceive,settings.SlideTackle
  local diameter=math.max(1.25,(physics and physics.BallRadius or 1)*2)
  local bottom,top,width=math.huge,-math.huge,math.huge
  for _,part in bodies.Parts do
   bottom=math.min(bottom,part.CFrameOffset.Y-part.Size.Y*0.5)
   top=math.max(top,part.CFrameOffset.Y+part.Size.Y*0.5)
   width=math.min(width,part.Size.X,part.Size.Z)
  end
  local options=assist and assist.Constants or{}
  local tuning={saveX=(air.Size.X+diameter)*0.5,saveY=(air.Size.Y+diameter)*0.5,
   saveZ=(air.Size.Z+diameter)*0.5+c[4].SaveReachStuds,saveDrop=air.CFrameOffset.Y,
   tackleX=(tackle.Size.X+width)*0.5,tackleY=(tackle.Size.Y+top-bottom)*0.5,
   tackleZ=(tackle.Size.Z+width)*0.5,tackleAhead=-tackle.CFrameOffset.Z,
   tackleDrop=tackle.CFrameOffset.Y,body=(top+bottom)*0.5,
   lift=options.MaximumVerticalVelocityChange or 0,liftGravity=options.LiftGravityPerStud or 0}
  store(c[1],tuning);return tuning
 end
end
function F.GoalFrame(c)
 return function(root)
  local practice=c[1]('Client.Gameplay.PracticeSession')
  local ok,part=pcall(practice and practice.GetDefendedGoalPart)
  local target
  if not ok or typeof(part)~='Instance'then
   local team=c[3]();local map=c[4]:FindFirstChild('Map');local data=map and map:FindFirstChild('Data')
   local own=team and data and data:FindFirstChild(team)
   part=own and own:FindFirstChild('Goal')
   local settings=c[1]('Modules.Gameplay.MatchSettings')
   local good,opposing=pcall(settings and settings.GetOpposingTeamName,team)
   local other=good and type(opposing)=='string'and data and data:FindFirstChild(opposing)
   other=other and other:FindFirstChild('Goal')
   if other and other:IsA('BasePart')then target=other.Position end
  end
  if typeof(part)~='Instance'or not part:IsA('BasePart')then return nil end
  local delta=((target or root.Position)-part.Position)*c[5]
  if delta.Magnitude<0.01 then return nil end
  local normal=delta.Unit;local side=Vector3.new(-normal.Z,0,normal.X)
  local frame,size=part.CFrame,part.Size
  local function support(direction)
   local localDirection=frame:VectorToObjectSpace(direction)
   return (math.abs(localDirection.X)*size.X+math.abs(localDirection.Y)*size.Y+math.abs(localDirection.Z)*size.Z)*0.5
  end
  return{part=part,mouth=part.Position+normal*support(normal),side=side*support(side)}
 end
end
function F.Lead(c)
 return function()
  local ok,ping=pcall(c[1].GetNetworkPing,c[1])
  if ok and c[2](ping)then return math.clamp(ping*0.5+0.015,0.05,0.15)end
  return 0.065
 end
end

-- Original plan construction and initial selection, separated from listener
-- installation. The adapter starts steering only after a successful native Run.
function F.SelectPlan(c)
 return function(nativeChoice,cameraFrame,fallback)
  if type(nativeChoice)~='table'then return nil end
  local model,root=c[2](),c[3]()
  local forward=c[4].GetFlatUnit(cameraFrame.LookVector,fallback)
  if not model or not root or not forward then return nil end
  local renderer=c[5]('Client.Gameplay.Ball.Renderer')
  local ok,ball=pcall(renderer.GetTargetPosition,nil,root.Position)
  if not ok or typeof(ball)~='Vector3'then return nil end
  local threshold=math.cos(math.rad(c[6].DiveAimFov*0.5))
  local offset=(ball-root.Position)*c[7];local fromCamera=(ball-cameraFrame.Position)*c[7]
  if offset.Magnitude<0.5 then return nil end
  if offset.Unit:Dot(forward)<threshold and(fromCamera.Magnitude<0.5 or fromCamera.Unit:Dot(forward)<threshold)then return nil end
  c[8]()
  local grounding=c[5]('Modules.Characters.Grounding')
  local good,stand=pcall(grounding and grounding.GetStandingY,model:FindFirstChildOfClass('Humanoid'),root)
  local state={root=root,started=os.clock(),lead=c[9](),distance=c[10].GetDistance(model),
   standY=good and c[11](stand)and stand or root.Position.Y,goal=c[12](root),samples={},threatChecked=-math.huge,
   plan={trav={},ys={},lift={},targets={},held={},count=0,n=0,step=0.02,caps={3,1.5,1.5},got={0,0,0}}}
  if not c[13](state,root,nil,c[14](),0.02)then return nil end
  local direction=c[15](state.plan,root,forward,math.rad(10),0)
  local right=Vector3.new(-forward.Z,0,forward.X)
  local f,r=direction:Dot(forward),direction:Dot(right)
  local named=c[4].DirectionChoices[c[4].GetDirectionName(f,r)]
  local choice={Name=named and named.Name or nativeChoice.Name,Forward=f,Right=r}
  state.choice=choice
  return choice,state
 end
end
return F

end)()
local construct=(function()
-- Original native factories plus the differentially checked VM functions.
-- The builder supplies N and F from the preserved capture and readable module.
return function(c)
 local N,F=c.Native,c.Readable
 local settings,runtime=c.Settings,c.Runtime
 local player,world=c.Player,c.World
 local resolve=c.Resolve
 local flat=Vector3.new(1,0,1)
 local constants={};local function cell(v)local x={[6]=5};x[4]=x;x[5]=v;return x end
 local tuning=cell();local constantCell=cell(constants)
 local finite=F.Finite({})
 local own=F.OwnCharacter({player})
 local root=F.LocalRoot({own})
 local team=F.OwnTeam({own,resolve})
 local actors=F.Actors({world,constantCell})
 local actorForUser=F.ActorForUser({resolve,constantCell})
 local eligible=F.Eligible({resolve,constantCell,team})
 local reader=F.ReadPhase({resolve,player,actorForUser,eligible})
 local phase=function()
  local name,model,state,flightWorld=reader()
  c.Stats.targetMode=name=='locked'and'confirmed volley block'or name=='flight'and'actual flight'or name
  if name=='locked'and not settings.CoverVolley then return nil end
  return name,model,state,flightWorld
 end
 local position=F.Position({resolve,constantCell})
 local velocity=F.Velocity({resolve,constantCell})
 local delay=F.DisplayDelay({resolve})
 local clock=F.Clock({resolve,finite,world})
 local dive=assert(resolve('Modules.Actions.GoalkeeperDive'))
 local motion=assert(resolve('Modules.Actions.ActionMotion'))
 local tune=F.Tuning({tuning,resolve,constantCell,dive.Constants})
 local addTrack=F.AddTrack({})
 local sampleAt=N[97]({})
 local flight=F.FlightSamples({resolve,constantCell,finite})
 local rawThreat=F.VolleyThreat({resolve,constantCell,own,actors,eligible,finite})
 local threat=function(...)if settings.CoverVolley then return rawThreat(...)end;return nil end
 local carrier=N[94]({resolve,velocity,flat,delay,settings,tuning,addTrack})
 local carrierTracks=N[37]({position,resolve,carrier,velocity,flat,delay,settings,tuning,addTrack})
 local volleyTracks=N[59]({position,velocity,flat,delay,tuning,addTrack,sampleAt})
 local flightTracks=N[76]({addTrack,sampleAt})
 local score=N[31]({tuning})
 local search=N[114]({dive,score})
 local contact=N[41]({tuning,flat})
 local optimize=F.Optimize({search,constantCell,contact,flat})
 local refresh=N[64]({phase,dive.Constants,dive,tuning,carrierTracks,finite,resolve,position,volleyTracks,flight,threat,sampleAt,flightTracks})
 local goal=F.GoalFrame({resolve,constantCell,team,world,flat})
 local lead=F.Lead({player,finite})
 local selectPlan=F.SelectPlan({constantCell,own,root,motion,resolve,settings,flat,tune,lead,dive,finite,goal,refresh,clock,optimize})
 local update=N[116]({runtime,settings,dive.Constants,dive,c.UpdateWorld or world,refresh,clock,optimize,score,motion})
 local api={SelectPlan=selectPlan,ReadPhase=reader,GetTuning=tune,Score=score,Optimize=optimize,Refresh=refresh}
 function api.Update(state)
  if not settings.CoverVolley then
   state.threatKey,state.threatAt,state.striker,state.laterAt,state.later=nil,nil,nil,nil,nil
  end
  return update(state)
 end
 return api
end

end)()
return function(context)context.Native=N;context.Readable=F;return construct(context)end

end)()
-- Lifecycle adapter for the restored Premium contact planner.
local env=getgenv()
local previous=env.ForbiddenDiveAim
local saved=previous and table.clone(previous.Settings)
if previous then previous.Destroy()end
local player=game:GetService('Players').LocalPlayer
local run=game:GetService('RunService')
local replicated=game:GetService('ReplicatedStorage')
local cache={}
local function resolve(path)
 if cache[path]~=nil then return cache[path]or nil end
 local object=replicated
 for name in path:gmatch('[^.]+')do object=object and object:FindFirstChild(name)end
 local ok,value=pcall(require,object)
 cache[path]=ok and type(value)=='table'and value or false
 return cache[path]or nil
end
local dive=assert(resolve('Modules.Actions.GoalkeeperDive'))
local match=assert(resolve('Modules.Gameplay.MatchSettings'))
local renderer=assert(resolve('Client.Gameplay.Ball.Renderer'))
local dodge=assert(resolve('Modules.Actions.Dodge'))
local ragdoll=assert(resolve('Modules.Characters.Ragdoll'))
local settings={DiveAimbot=false,DiveAimFov=180,Range=65,CoverVolley=true,AutoTackleLead=100}
if saved then for k,v in saved do if type(settings[k])==type(v)then settings[k]=v end end end
local runtime={Running=true}
local stats={aimed=0,updates=0,errors={},plans=0,maxPlanMs=0,maxUpdateMs=0}
local tracked
local pending=setmetatable({},{__mode='k'})
local function stopTracking()
 local state=tracked;tracked=nil
 if state and state.connection then state.connection:Disconnect()end
end
local function allowed()
 if not runtime.Running or not settings.DiveAimbot then return false end
 local model=player.Character
 local humanoid=model and model:FindFirstChildOfClass('Humanoid')
 if not humanoid or humanoid.Health<=0 or not match.IsGoalkeeperCharacter(model)then return false end
 if ragdoll.IsActorRagdolled(model)or dodge.IsDribbling(model)then return false end
 local shot=env.KaliRecoveredShotAim
 if env.ForbiddenPassAssist and env.ForbiddenPassAssist.IsOffensiveBusy()then return false end
 if shot and shot.IsOwnVolleyCombo and shot.IsOwnVolleyCombo()then return false end
 return true
end
local updateWorld=setmetatable({},{__index=function(_,key)
 if key=='CurrentCamera'then
  if tracked and type(tracked.basis)=='function'then
   local ok,frame=pcall(tracked.basis)
   if ok and typeof(frame)=='CFrame'then return{CFrame=frame}end
  end
  return workspace.CurrentCamera
 end
 return workspace[key]
end})
local core=createOriginalDiveCore({Settings=settings,Runtime=runtime,Player=player,World=workspace,
 UpdateWorld=updateWorld,Resolve=resolve,Stats=stats})
local function plan(choice,frame,fallback)
 local tackle=env.KaliRecoveredTackle
 if tackle and tackle.Settings and type(tackle.Settings.AutoTackleLead)=='number'then settings.AutoTackleLead=tackle.Settings.AutoTackleLead end
 local started=os.clock()
 local result=table.pack(pcall(core.SelectPlan,choice,frame,fallback))
 stats.plans+=1;stats.maxPlanMs=math.max(stats.maxPlanMs,(os.clock()-started)*1000)
 if not result[1]then
  if #stats.errors<10 then stats.errors[#stats.errors+1]=tostring(result[2])end
  return nil
 end
 return result[2],result[3]
end
local original=dive.GetDirectionChoice
local replacement=function(inputDirection,cameraFrame,fallback,...)
 local choice=original(inputDirection,cameraFrame,fallback,...)
 if not allowed()or not cameraFrame then return choice end
 local keeper=env.KaliRecoveredKeeper
 if keeper and keeper.IsExecutingDive and keeper.IsExecutingDive()then return choice end
 local selected,state=plan(choice,cameraFrame,fallback)
 if selected and state then
  state.ballId=renderer.GetMatchBallId();pending[selected]=state
  return selected
 end
 return choice
end
local nativeRun=dive.Run
local replacementRun=function(root,humanoid,choice,basis,options,...)
 local keeper=env.KaliRecoveredKeeper
 -- The automatic keeper already verified this exact native motion/contact.
 -- A second solver must not steer it into another ball/receiver trajectory.
 if keeper and keeper.IsExecutingDive and keeper.IsExecutingDive()
  or options and options.ForbiddenCarrierOwner~=nil then
  pending[choice]=nil;stopTracking()
  return nativeRun(root,humanoid,choice,basis,options,...)
 end
 if not allowed()or root.Parent~=player.Character then return nativeRun(root,humanoid,choice,basis,options,...)end
 local state=pending[choice];pending[choice]=nil
 if not state or state.root~=root or os.clock()-state.started>.15 or state.ballId~=renderer.GetMatchBallId()then
  local ok,frame=false,nil
  if type(basis)=='function'then ok,frame=pcall(basis)end
  if not ok or typeof(frame)~='CFrame'then local camera=workspace.CurrentCamera;frame=camera and camera.CFrame end
  if frame then local _,built=plan(choice,frame,frame.LookVector);state=built end
 end
 if not state then return nativeRun(root,humanoid,choice,basis,options,...)end
 local selected=table.clone(choice)
 local result=nativeRun(root,humanoid,selected,basis,options,...)
 if not result then return result end
 stopTracking()
 state.root,state.character,state.choice,state.basis=root,root.Parent,selected,basis
 state.ballId,state.started=renderer.GetMatchBallId(),os.clock()
 tracked=state;stats.aimed+=1
 state.connection=run.PreSimulation:Connect(function()
  if tracked~=state then return end
  if player.Character~=state.character or renderer.GetMatchBallId()~=state.ballId or not allowed()then stopTracking();return end
  local started=os.clock()
  local ok,active=pcall(core.Update,state)
  stats.maxUpdateMs=math.max(stats.maxUpdateMs,(os.clock()-started)*1000)
  if not ok then if #stats.errors<10 then stats.errors[#stats.errors+1]=tostring(active)end;stopTracking();return end
  if not active then stopTracking();return end
  stats.updates+=1
 end)
 return result
end
dive.GetDirectionChoice=replacement
dive.Run=replacementRun
local api={Settings=settings,Stats=stats,Version='2026-11-27-r13-verified-keeper-dive-ownership'}
function api.SetEnabled(enabled)settings.DiveAimbot=enabled==true;if not settings.DiveAimbot then stopTracking();table.clear(pending)end end
function api.Status()
 return{enabled=settings.DiveAimbot,connected=runtime.Running,tracking=tracked~=nil,aimed=stats.aimed,
 updates=stats.updates,errors=#stats.errors,targetMode=stats.targetMode,coverVolley=settings.CoverVolley,
 originalNativeCore=true,plans=stats.plans,maxPlanMs=stats.maxPlanMs,maxUpdateMs=stats.maxUpdateMs}
end
function api.Probe()
 local phase=core.ReadPhase()
 local tuning=core.GetTuning()
 return{phase=phase,tuning=tuning,actionsSent=false}
end
function api.Destroy()
 runtime.Running=false;stopTracking();table.clear(pending)
 if dive.GetDirectionChoice==replacement then dive.GetDirectionChoice=original end
 if dive.Run==replacementRun then dive.Run=nativeRun end
 if env.ForbiddenDiveAim==api then env.ForbiddenDiveAim=nil end
end
env.ForbiddenDiveAim=api
print('KALI_DIVE_AIM_V28_ORIGINAL_READY')

end)()
end

local function normalizeInterfaceSettings(input,resetHeld)
 local out=table.clone(input or{})
 if type(out['keeper.enabled'])~='boolean'and type(out['keeper.AutoGoalkeeper'])=='boolean'then out['keeper.enabled']=out['keeper.AutoGoalkeeper']end
 if resetHeld then
  for id,key in {keeper='keeper.enabled',dive='dive.enabled',stamina='stamina.enabled'}do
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
local GUI_NAME = "ForbiddenVikiCollectionR19FIXUI"
local HUD_NAME = "ForbiddenVikiCollectionR19FIXHUD"
local PREF_PATH = "ForbiddenVikiCollectionR19FIX/vesper-ui.json"
local CONFIG_DIR = "ForbiddenVikiCollectionR19FIX/configs"
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local API = { version = VERSION, Components = {} }
local alive = true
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
		FS.writeJSON(PREF_PATH, prefs)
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
local BINDS={{id="ui.menuKey",title="Открыть меню"},{id="bind.keeper",title="Auto Goalkeeper",toggle="keeper.enabled",mode="bindmode.keeper"},{id="bind.dive",title="Dive Aimbot",toggle="dive.enabled",mode="bindmode.dive"},{id="bind.stamina",title="Бесконечная стамина",toggle="stamina.enabled",mode="bindmode.stamina"}}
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
 local ownerInput
	local function fromX(x)
		local a = track.AbsolutePosition.X
		local w = math.max(1, track.AbsoluteSize.X)
		return min + (max - min) * clamp((x - a) / w, 0, 1)
	end
	on(hit.InputBegan, function(input)
		if not isClick(input) then return end
		ownerInput=input
		dragging = true
		Popup.close()
		tw(knob, 0.15, { Size = UDim2.fromOffset(19, 19) }, Enum.EasingStyle.Back)
		commit(fromX(input.Position.X))
	end)
	on(UIS.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input==ownerInput) then
			commit(fromX(input.Position.X))
		end
	end)
	on(UIS.InputEnded, function(input)
		if dragging and input==ownerInput then
			dragging = false
			tw(knob, 0.25, { Size = UDim2.fromOffset(14, 14) }, Enum.EasingStyle.Back)
		end
	end)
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
local brandSub=text(side, "Вратарь / R19 FIX", 11, FONT.semi, "muted", { Position = UDim2.fromOffset(56, 36), Size = UDim2.new(1, -74, 0, 16) })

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
 stamina={bind="bind.stamina",title="Бесконечная стамина",toggle="stamina.enabled",icon="plus",page="movement"}}
local FEATURE_ORDER={"keeper","dive","stamina"}
local treeBranches={}
local branchFor={keeper='Вратарь',dive='Ручной Dive',stamina='Стамина'}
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
 end
 do
 local page=Page("goalkeeper","Goalkeeper","Автоматический вратарь и позиционирование","shield","ИГРА")
 local _,a=FeatureCard(page,"keeper")
 a:slider({key="keeper.KeeperSaveReserveMs",label="Запас до пересечения ворот",min=0,max=200,step=1,suffix=" мс"})
 a:buttons({
  {text="0 мс",callback=function()if options.Action then options.Action("keeperReserveZero")end end},
  {text="45 мс",callback=function()if options.Action then options.Action("keeperReserve45")end end},
  {text="Сброс",callback=function()if options.Action then options.Action("resetKeeperReserve")end end},
 })
 a:label("Меньший запас разрешает более поздний контакт с мячом. Значение по умолчанию — 45 мс. Радиус ближнего отбора — 12 studs.")
 a:label("Для сейвов нужна активная роль вратаря.")
 choose(a,"keeper.KeeperStyle","Стиль",{"Legit","Blatant"},{Legit="Legit",Blatant="Blatant"})
 a:label("Стиль не переключается сам. Blatant автоматически выбирает доступный сейв по полёту мяча; Legit сохраняет свою реакцию. При владении соперника используется отдельный ближний Dive.")
 a:slider({key="keeper.LegitReactionMs",label="Время реакции",min=0,max=500,step=10,suffix=" ms"})
 a:slider({key="keeper.KeeperMissMargin",label="Запас вокруг ворот",suffix=" studs",min=0,max=5,step=0.25})
 choose(a,"keeper.KeeperDiveFilter","Направления прыжка",{"Forward","Left","Right","Left + Right","All"},{Forward="Вперёд",Left="Влево",Right="Вправо",["Left + Right"]="Влево и вправо",All="Все"})
 a:toggle({key="keeper.KeeperManualFirst",label="Приоритет ручного управления"})
 a:toggle({key="keeper.KeeperFriendCheck",label="Учитывать друзей"})
 a:toggle({key="keeper.KeeperReactToMisses",label="Реагировать на удары мимо"})
 a:toggle({key="keeper.KeeperTryEveryShot",label="Пытаться отбить каждый удар"})
 a:toggle({key="keeper.KeeperHighBallJumps",label="Прыжки за высокими мячами"})
 a:toggle({key="keeper.KeeperJumpThenDive",label="Прыжок перед броском"})
 _,a=FeatureCard(page,"dive")
 a:label("Наведение ручного Dive: полёт мяча и доступность контакта.")
 a:toggle({key="dive.coverVolley",label="Навес: перекрывать подтверждённый подхват",desc="Проверяет реальную возможность Volley у соперников и перекрывает подхват или последующий удар."})
 a:slider({key="dive.fov",label="Угол наведения",min=30,max=360,step=10,suffix="°"})
 a:slider({key="dive.range",label="Дистанция захвата мяча",min=5,max=100,step=5,suffix=" studs"})
 local b=Section(page,"Позиционирование")
 b:toggle({key="keeper.KeeperAutoPosition",label="Автоматически занимать позицию"})
 b:toggle({key="keeper.KeeperTrackBall",label="Следовать за полётом мяча",desc="Смещаться к стороне мяча при пасах, даже пока принимающий игрок не определён. Работает с автоматическим позиционированием; сам по себе не вызывает Dive."})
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
  if b.action and c.Action then c.Action(b.abortAction or'abortFakeShot')end
  actionHeld[b.id]=nil
  if b.toggle and held[b.toggle]then held[b.toggle]=nil;c.Set(b.toggle,false)end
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
   for _,b in c.Binds do if b.abortAction then c.Action(b.abortAction)end end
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
API.ResetSetting=resetSetting
API.ResetAll=function()
 releaseHeld()
 for key,value in pairs(options.Defaults or{})do set(key,value)end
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
local stamina=assert(env.KaliRecoveredStamina,'Viki: stamina missing')
local dive=assert(env.ForbiddenDiveAim,'Viki: Dive Aimbot missing')
local settingsPath='ForbiddenVikiCollectionR19FIX/settings.json'
local values={['keeper.enabled']=true,['stamina.enabled']=true,['dive.enabled']=true,
 ['dive.coverVolley']=true,['dive.fov']=180,['dive.range']=65,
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
  if type(makefolder)=='function'then pcall(makefolder,'ForbiddenVikiCollectionR19FIX')end
  writefile(settingsPath,game:GetService('HttpService'):JSONEncode({version=1,settings=values}))
 end)
end
local function changed(key,value)
 if values[key]==nil or type(values[key])~=type(value)then return end
 values[key]=value
 if key=='keeper.enabled'or key=='keeper.AutoGoalkeeper'then
  values['keeper.enabled']=value;values['keeper.AutoGoalkeeper']=value;keeper.SetEnabled(value)
 elseif key=='stamina.enabled'then stamina.SetEnabled(value)
 elseif key=='dive.enabled'then dive.SetEnabled(value)
 elseif key=='dive.coverVolley'then dive.Settings.CoverVolley=value
 elseif key=='dive.fov'then dive.Settings.DiveAimFov=math.clamp(value,30,360)
 elseif key=='dive.range'then dive.Settings.Range=math.clamp(value,5,100)
 elseif key:sub(1,7)=='keeper.'then
  local field=key:sub(8)
  if type(keeper.Settings[field])==type(value)then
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
 dive.Destroy();keeper.Destroy();stamina.Destroy()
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
env.ForbiddenViki={Version='2026-11-30-viki-collection-r19fix',UI=ui,Keeper=keeper,Dive=dive,Stamina=stamina,Destroy=unload}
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
  ui:SetFeatureStatus('stamina',stamina.Status().enabled and'Включено'or'Выключено')
  task.wait(.4)
 end
end)
save()
print('FORBIDDEN_VIKI_R19FIX_READY; Insert menu')
return env.ForbiddenViki

end,
})
