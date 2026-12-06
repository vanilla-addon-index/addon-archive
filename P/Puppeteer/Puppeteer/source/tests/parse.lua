for i = 1, table.getn(arg) do
    assert(loadfile(arg[i]))
end
