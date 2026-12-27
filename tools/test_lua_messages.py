#!/usr/bin/env python3
import os
import tempfile
import unittest

import lua_messages

HELLO = 'local function hello() sendClientCommand(getPlayer(), "M", "hello", {}) end\n'
READS = 'Events.OnServerCommand.Add(function(module, command, args) seat = args.seat end)\n'


class Messages(unittest.TestCase):
    def found(self, **files):
        with tempfile.TemporaryDirectory() as folder:
            for name, lua in files.items():
                with open(os.path.join(folder, name + '.lua'), 'w', encoding='utf-8') as file:
                    file.write(lua)
            mod = lua_messages.Mod(folder)
            return len(set(mod.too_early())), len(set(mod.can_be_empty()))

    def early(self, count, **files):
        self.assertEqual(self.found(**files)[0], count)

    def empty(self, count, message, reader=READS):
        self.assertEqual(self.found(server='sendServerCommand(p, "M", "belt", %s)\n' % message, client=reader)[1], count)

    def test_early_named_handler(self):
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(hello)')

    def test_early_inline_handler(self):
        self.early(1, a='Events.OnCreatePlayer.Add(function(_, player) sendClientCommand(player, "M", "hello", {}) end)')

    def test_early_through_two_functions(self):
        self.early(1, a=HELLO + 'local function begin() if isClient() then hello() end end\nEvents.OnGameStart.Add(function() begin() end)')

    def test_early_through_pcall(self):
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() pcall(hello) end)')
        self.early(1, a='Events.OnGameStart.Add(function() pcall(function() sendClientCommand("M", "x", {}) end) end)')

    def test_early_in_another_file(self):
        self.early(1, Net='Net = {}\nfunction Net.ask() sendClientCommand("M", "x", {}) end', Start='Events.OnGameStart.Add(function() Net.ask() end)')

    def test_early_as_a_table_member(self):
        self.early(1, a='local C = {}\nC.hello = function() sendClientCommand("M", "x", {}) end\nEvents.OnGameStart.Add(C.hello)')
        self.early(1, a='local C = {}\nfunction C:ask() sendClientCommand("M", "x", {}) end\nfunction C:go() self:ask() end\nEvents.OnGameStart.Add(function() C:go() end)')

    def test_later_is_fine(self):
        self.early(0, a=HELLO + 'Events.OnTick.Add(hello)')
        self.early(0, a=HELLO + 'Events.OnGameStart.Add(function() Events.OnTick.Add(hello) end)')
        self.early(0, a='Events.OnGameStart.Add(function() Events.OnTick.Add(function() sendClientCommand("M", "x", {}) end) end)')
        self.early(0, a='Events.OnGameStart.Add(function() button.onclick = function() sendClientCommand("M", "x", {}) end end)')

    def test_early_events(self):
        for event in ('OnLoad', 'OnNewGame', 'OnInitWorld', 'OnPreMapLoad'):
            with self.subTest(event):
                self.early(1, a=HELLO + 'Events.%s.Add(hello)' % event)

    def test_what_only_runs_without_a_server_is_fine(self):
        self.early(0, a=HELLO + 'Events.OnGameStart.Add(function() if not isClient() then if a then b() end hello() end end)')
        self.early(0, a=HELLO + 'Events.OnGameStart.Add(function() if isClient() then return end hello() end)')
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() if not isClient() then a() else hello() end end)')
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() if not isClient() then a() end hello() end)')
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() if not isClient() then return end hello() end)')

    def test_leaving_a_branch_does_not_leave_the_function(self):
        leaves = 'if isClient() then return end'
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() if x then ' + leaves + ' end hello() end)')
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() for i = 1, 2 do ' + leaves + ' end hello() end)')
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() if x then ' + leaves + ' else hello() end end)')
        self.early(1, a=HELLO + 'Events.OnGameStart.Add(function() repeat ' + leaves + ' until x hello() end)')
        self.early(0, a=HELLO + 'Events.OnGameStart.Add(function() if x then ' + leaves + ' hello() end end)')
        self.early(0, a=HELLO + 'Events.OnGameStart.Add(function() if x then y() end ' + leaves + ' hello() end)')

    def test_a_method_of_an_object_made_here(self):
        maker = 'local C = {}\nfunction C.new() return C end\nfunction C:ask() sendClientCommand("M", "x", {}) end\n'
        self.early(1, a=maker + 'Events.OnGameStart.Add(function() local o = C.new() o:ask() end)')
        self.early(1, a=maker + 'Events.OnGameStart.Add(function() local o = C:new() o:ask() end)')
        self.early(0, a=maker + 'Events.OnGameStart.Add(function() local o = D.new() o:ask() end)')

    def test_the_same_name_elsewhere_is_another_function(self):
        sender = 'local Row = {}\nfunction Row:add() sendClientCommand("M", "x", {}) end\nlocal function add() sendClientCommand("M", "x", {}) end'
        self.early(0, a=sender, b='Events.OnGameStart.Add(function() local list = {} list:add(1) add() end)')
        self.early(1, a='Row = {}\nfunction Row:add() sendClientCommand("M", "x", {}) end', b='Events.OnGameStart.Add(function() Row:add() end)')

    def test_words_in_text_and_comments_are_no_calls(self):
        self.early(0, a='Events.OnGameStart.Add(function() print("sendClientCommand(") --[[ sendClientCommand() ]] end) -- sendClientCommand()')

    def test_blocks_end_where_lua_ends_them(self):
        body = 'for i = 1, 2 do if i then while true do break end end end repeat local x = 1 until x\n'
        self.early(0, a='Events.OnGameStart.Add(function() ' + body + ' end)\n' + HELLO)
        self.early(1, a='Events.OnGameStart.Add(function() ' + body + ' sendClientCommand("M", "x", {}) end)')

    def test_empty_when_every_value_is_a_field_or_a_result(self):
        self.empty(1, '{ seat = record(p).seat }')
        self.empty(1, '{ seat = find(p), other = a.b[1] }')
        self.empty(1, '{ seat = ready and place }')

    def test_not_empty_with_one_sure_value(self):
        for message in ('{ seat = record(p).seat, on = true }', '{ seat = record(p).seat or 0 }', '{ on = a.b == c.d }',
                        '{ id = p:getOnlineID() }', '{ seat = seat }', '{ list = { a.b } }', '{ dead = p:isDead() }', '{ n = ZombRand(5) }', '{ n = math.floor(a.b) }', '{ "text" }', '{ ["seat"] = 1 }'):
            with self.subTest(message):
                self.empty(0, message)

    def test_empty_is_fine_when_the_reader_looks_first(self):
        for look in ('if not args then return end', 'args = args or {}', 'if type(args) ~= "table" then return end', 'if module == "M" and args then return end'):
            with self.subTest(look):
                self.empty(0, '{ seat = record(p).seat }', 'Events.OnServerCommand.Add(function(module, command, args) %s seat = args.seat end)' % look)

    def test_empty_is_fine_when_nobody_reads_it(self):
        self.empty(0, '{ seat = record(p).seat }', 'Events.OnServerCommand.Add(function(module, command) beep() end)')


if __name__ == '__main__':
    unittest.main()
