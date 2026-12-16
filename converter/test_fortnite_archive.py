"""Offline geometric checks for the archive importer (no game or Blender required)."""
import json,struct,unittest
import numpy as np
from fortnite_archive_to_vian import GLB,norm

class ImportTests(unittest.TestCase):
    def fixture(self):
        raw=struct.pack('<2f6f8f',0,1,1,0,0,3,0,0,0,0,0,1,0,0,1,0)
        d={'asset':{'version':'2.0'},'nodes':[{'children':[1],'scale':[2,1,1]},{'translation':[1,0,0]}],
           'bufferViews':[{'byteOffset':0},{'byteOffset':8},{'byteOffset':32}],
           'accessors':[{'bufferView':0,'componentType':5126,'type':'SCALAR','count':2},{'bufferView':1,'componentType':5126,'type':'VEC3','count':2},{'bufferView':2,'componentType':5126,'type':'VEC4','count':2}],
           'animations':[{'samplers':[{'input':0,'output':1},{'input':0,'output':2}],
                          'channels':[{'sampler':0,'target':{'node':1,'path':'translation'}},{'sampler':1,'target':{'node':0,'path':'rotation'}}]}]}
        js=json.dumps(d).encode();js+=b' '*((-len(js))%4)
        return GLB(struct.pack('<4sII',b'glTF',2,28+len(js)+len(raw))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(raw),b'BIN\0')+raw)
    def test_scaled_parent_rotation_and_coordinate_basis(self):
        world=self.fixture().world(np.array([.5]))
        np.testing.assert_allclose(world[1][0][0],[0,0,4],atol=1e-6)
    def test_bind_pose_is_not_first_animation_frame(self):
        world=self.fixture().world(np.array([.5]),False)
        np.testing.assert_allclose(world[1][0][0],[2,0,0],atol=1e-6)
    def test_dedup_unicode_and_punctuation(self):
        self.assertEqual(norm('  Blinding Lights! '),norm('BLINDING-LIGHTS'))
        self.assertEqual(norm('cliché'),norm('Cliche'))

if __name__=='__main__':unittest.main()
