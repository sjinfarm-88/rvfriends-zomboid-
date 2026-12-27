import sys
import tempfile
import unittest
from pathlib import Path

import pack

sys.path.insert(0, str(pack.HERE.parent))
from model_files import pack_models


def write_mod(root, mod_id, info='', files=None):
    version = Path(root) / mod_id / '42'
    version.mkdir(parents=True)
    (version / 'mod.info').write_text(f'name={mod_id}\nid={mod_id}\n{info}', encoding='utf-8')
    for name, text in (files or {}).items():
        path = version / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding='utf-8')


def a_pack(*mods, **extra):
    return {'id': 'relief', 'title': 'RVF Relief', 'tags': ['Build 42'], 'mods': list(mods), 'outside': {},
            'lead': 'Lead.', 'features': ['One'], **extra}


class PackTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / 'mods'

    def check(self, the_pack):
        return pack.check_pack(the_pack, pack.find_mods([self.root]))

    def test_a_mod_that_works_alone_passes(self):
        write_mod(self.root, 'One', files={'media/lua/client/One/A.lua': 'require "One/B"',
                                           'media/lua/shared/One/B.lua': 'return {}'})
        self.assertEqual(self.check(a_pack('One')), ([], []))

    def test_a_requirement_outside_the_pack_fails(self):
        write_mod(self.root, 'One', 'require=\\Two\n')
        self.assertIn('One needs Two, which is not in this pack', self.check(a_pack('One'))[0])
        self.assertEqual(self.check(a_pack('One', outside={'Two': 'why'}))[0], [])

    def test_a_lua_file_of_another_mod_fails(self):
        write_mod(self.root, 'One', files={'media/lua/client/One/A.lua': 'local t = require("Two/Core")'})
        write_mod(self.root, 'Two', files={'media/lua/shared/Two/Core.lua': 'return {}'})
        self.assertIn('One loads the Lua file two/core, which only Two has', self.check(a_pack('One'))[0])
        self.assertEqual(self.check(a_pack('One', 'Two'))[0], [])

    def test_a_lua_file_that_stops_without_the_other_mod_may_load_its_files(self):
        write_mod(self.root, 'One', files={
            'media/lua/client/One/Tab.lua': 'if One.Tab or not One.modIsOn("Two") then return end\nrequire "Two/Core"'})
        write_mod(self.root, 'Two', files={'media/lua/shared/Two/Core.lua': 'return {}'})
        errors, notes = self.check(a_pack('One'))
        self.assertEqual(errors, [])
        self.assertIn('One looks for Two: make sure it runs without it', notes)

    def test_items_of_another_mod_are_pointed_out(self):
        write_mod(self.root, 'One', files={'media/lua/client/A.lua': 'add("Two.Helm")'})
        write_mod(self.root, 'Two', files={'media/scripts/two.txt': 'module Two\n{\n}\n'})
        self.assertIn('One names things of Two', self.check(a_pack('One'))[1][0])

    def test_a_jar_needs_its_source_and_names_viewpoint(self):
        write_mod(self.root, 'One', 'require=\\ZombieBuddy\n', {'media/java/One.jar': 'x'})
        the_pack = a_pack('One', outside={'ZombieBuddy': 'why', 'Viewpoint': 'why'})
        self.assertIn('One has a jar without its source', self.check(the_pack)[0])
        source = self.root / 'One/42/src/Main.java'
        source.parent.mkdir()
        source.write_text('import viewpoint.Look;\n', encoding='utf-8')
        self.assertEqual(self.check(the_pack)[0], ['One uses Viewpoint without requiring it'])

    def test_words_for_friends_fail(self):
        write_mod(self.root, 'One', 'description=For the RV Friends servers.\n')
        self.assertIn('written for friends', self.check(a_pack('One'))[0][0])

    def test_build_makes_the_upload_folder_and_leaves_the_mod_alone(self):
        write_mod(self.root, 'One', files={'media/a.txt': 'a'})
        (self.root / 'One/42/media/a.txt').chmod(0o444)
        out = self.root.parent / 'out'
        made = pack.build_pack(a_pack('One'), pack.find_mods([self.root]), out)
        mod = made / 'Contents/mods/One'
        self.assertTrue((mod / 'common/about.txt').is_file())
        self.assertTrue((mod / 'PERMISSIONS.txt').is_file())
        self.assertTrue((mod / '42/media/a.txt').stat().st_mode & 0o200, 'a write-protected file came out write-protected')
        self.assertIn('poster=poster.png', (mod / '42/mod.info').read_text(encoding='utf-8'))
        self.assertEqual(pack.png_size(made / 'preview.png'), (256, 256))
        text = (made / 'workshop.txt').read_text(encoding='utf-8')
        self.assertIn('title=RVF Relief\n', text)
        self.assertIn('visibility=private\n', text)
        self.assertNotIn('poster', (self.root / 'One/42/mod.info').read_text(encoding='utf-8'))
        with self.assertRaises(SystemExit):
            pack.build_pack(a_pack('One'), pack.find_mods([self.root]), out)

    def test_build_adds_source_from_elsewhere_and_leaves_files_out(self):
        write_mod(self.root, 'One', 'require=\\ZombieBuddy\n', {'media/java/One.jar': 'x', 'media/lua/client/Menu.lua': ''})
        source = self.root.parent / 'engine'
        source.mkdir()
        for name in ('Main.java', 'game.jar'):
            (source / name).write_text('class Main {}', encoding='utf-8')
        mods = pack.find_mods([self.root])
        mods['One'].source = source
        the_pack = a_pack('One', outside={'ZombieBuddy': 'why'}, leaveOut={'One': ['media/lua/client/Menu.lua']})
        self.assertEqual(pack.check_pack(the_pack, mods), ([], []))
        mod = pack.build_pack(the_pack, mods, self.root.parent / 'out') / 'Contents/mods/One/42'
        self.assertTrue((mod / 'src/Main.java').is_file())
        self.assertFalse((mod / 'src/game.jar').exists())
        self.assertFalse((mod / 'media/lua/client/Menu.lua').exists())
        the_pack['leaveOut'] = {'One': ['media/gone.lua']}
        self.assertIn('no longer has', pack.check_pack(the_pack, mods)[0][0])

    def test_models_from_the_other_repository_are_checked_and_built_in(self):
        write_mod(self.root, 'One', files={'media/lua/client/A.lua': ''})
        models = self.root.parent / 'RVF-Models'
        model = models / 'One/42/media/models_X/big one.obj'
        model.parent.mkdir(parents=True)
        model.write_text('v 0 0 0', encoding='utf-8')
        lists = pack_models(self.root.parent / 'packed', 'One', models / 'One', '1', 'https://example.com', None).parent
        mods = pack.find_mods([self.root])

        pack.add_models(mods, lists)
        self.assertIn('name a copy of it with --models', pack.check_pack(a_pack('One'), mods)[0][0])
        pack.add_models(mods, lists, models)
        self.assertEqual(pack.check_pack(a_pack('One'), mods), ([], []))
        made = pack.build_pack(a_pack('One'), mods, self.root.parent / 'out')
        self.assertEqual((made / 'Contents/mods/One/42/media/models_X/big one.obj').read_text(encoding='utf-8'), 'v 0 0 0')

        model.write_text('v 1 1 1', encoding='utf-8')
        self.assertIn('1 files in', pack.check_pack(a_pack('One'), mods)[0][0])
        model.unlink()
        self.assertIn('missing or of another version', pack.check_pack(a_pack('One'), mods)[0][0])


if __name__ == '__main__':
    unittest.main()
