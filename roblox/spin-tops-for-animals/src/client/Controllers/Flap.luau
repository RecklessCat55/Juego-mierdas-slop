--!strict
--[[
	Las alas de un volador aletean (piezas «Wing…L/R») y los rotores del dron giran
	(«Rotor»): sólo se mueven sus soldaduras, así que da igual quién coloque el modelo.
]]

local Flap = {}

type Limb = { weld: Weld, at: CFrame, side: number, pivot: Vector3 }
export type Set = { Limb }

function Flap.of(model: Model): Set
	local set: Set = {}
	--- hasta dónde llega el cuerpo: por ahí giran las alas
	local inner = math.huge
	for _, child in model:GetChildren() do
		local weld = child:FindFirstChildOfClass("Weld")
		if not weld or not child:IsA("BasePart") then
			continue
		end
		local side = string.match(child.Name, "^Wing([LR])")
		if side then
			table.insert(set, { weld = weld, at = weld.C0, side = if side == "L" then -1 else 1, pivot = Vector3.zero })
			inner = math.min(inner, math.abs(weld.C0.Position.X) - child.Size.X / 2)
		elseif string.find(child.Name, "^Rotor") then
			table.insert(set, { weld = weld, at = weld.C0, side = 0, pivot = Vector3.zero })
		end
	end
	for _, limb in set do
		limb.pivot = Vector3.new(limb.side * math.max(0, inner), limb.at.Position.Y, 0)
	end
	return set
end

--- `beat` es la fase del aleteo y `reach` cuánto suben las alas (radianes).
function Flap.step(set: Set, beat: number, reach: number)
	local angle = math.sin(beat) * reach
	for _, limb in set do
		if limb.side == 0 then
			limb.weld.C0 = limb.at * CFrame.Angles(0, beat * 2, 0)
		else
			local hinge = CFrame.new(limb.pivot)
			limb.weld.C0 = hinge * CFrame.Angles(0, 0, limb.side * angle) * hinge:Inverse() * limb.at
		end
	end
end

return Flap
