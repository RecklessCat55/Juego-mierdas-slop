--!strict
--[[ pcall con tipos cómodos: (salió bien, error). Para llamadas a servicios que pueden fallar. ]]

return function(fn: () -> ()): (boolean, any)
	return (pcall :: any)(fn)
end
