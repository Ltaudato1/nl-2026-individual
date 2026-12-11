local MAX_AMOUNT = 9007199254740991

local function fail(message)
    error(message, 0)
end

local function trim(text)
    return (text:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function read_participants(path)
    local names, paid = {}, {}
    for line in io.lines(path) do
        local name = trim(line)
        if name == '' or name:find('\t', 1, true) or paid[name] ~= nil then
            fail('invalid or duplicate participant: ' .. name)
        end
        names[#names + 1] = name
        paid[name] = 0
    end
    if #names == 0 then fail('participant list is empty') end
    return names, paid
end

local function read_expenses(path, paid)
    local total, line_number = 0, 0
    for line in io.lines(path) do
        line_number = line_number + 1
        line = line:gsub('\r$', '')
        local name, digits = line:match('^([^\t]+)\t([0-9]+)$')
        local amount = tonumber(digits)
        if not amount or amount <= 0 or amount > MAX_AMOUNT - total then
            fail('invalid expense on line ' .. line_number)
        end
        name = trim(name)
        if paid[name] == nil then
            fail('unknown payer on line ' .. line_number .. ': ' .. name)
        end
        paid[name] = paid[name] + amount
        total = total + amount
    end
    return total
end

local function create_report(names, paid, total)
    local rows = {'total_kop\t' .. string.format('%.0f', total), 'name\tpaid_kop\tshare_kop\tbalance_kop'}
    local debtors, creditors = {}, {}
    local share = math.floor(total / #names)
    local remainder = total - share * #names
    for i, name in ipairs(names) do
        local due = share + (i <= remainder and 1 or 0)
        local balance = paid[name] - due
        rows[#rows + 1] = string.format('%s\t%.0f\t%.0f\t%.0f', name, paid[name], due, balance)
        if balance < 0 then
            debtors[#debtors + 1] = {name = name, remaining = -balance}
        elseif balance > 0 then
            creditors[#creditors + 1] = {name = name, remaining = balance}
        end
    end

    rows[#rows + 1] = ''
    rows[#rows + 1] = 'from\tto\tamount_kop'
    local debit, credit = 1, 1
    while debtors[debit] and creditors[credit] do
        local sender, recipient = debtors[debit], creditors[credit]
        local transfer = math.min(sender.remaining, recipient.remaining)
        rows[#rows + 1] = string.format('%s\t%s\t%.0f', sender.name, recipient.name, transfer)
        sender.remaining = sender.remaining - transfer
        recipient.remaining = recipient.remaining - transfer
        if sender.remaining == 0 then debit = debit + 1 end
        if recipient.remaining == 0 then credit = credit + 1 end
    end
    return table.concat(rows, '\n') .. '\n'
end

local function main()
    if #arg ~= 3 then fail('usage: lua main.lua participants.txt expenses.tsv report.tsv') end
    local names, paid = read_participants(arg[1])
    local total = read_expenses(arg[2], paid)
    local report = create_report(names, paid, total)
    local file = assert(io.open(arg[3], 'w'))
    assert(file:write(report))
    assert(file:close())
    io.write(report)
end

local ok, problem = pcall(main)
if not ok then
    io.stderr:write(tostring(problem), '\n')
    os.exit(1)
end
