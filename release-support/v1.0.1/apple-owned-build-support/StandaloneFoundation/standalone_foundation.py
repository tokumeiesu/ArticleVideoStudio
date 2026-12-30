# SPDX-License-Identifier: Apache-2.0
from pathlib import Path

class IPhoneSDK:
    SDK_REL = Path('Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/SDKSettings.plist')

    @classmethod
    def link_inputs(cls, sdk):
        root = sdk / cls.SDK_REL.parent
        inputs = [root / 'usr/lib/libSystem.tbd']
        inputs.extend(root / f'System/Library/Frameworks/{name}.framework/{name}.tbd'
                      for name in ('UIKit', 'Foundation'))
        for item in inputs:
            if not item.is_file() or item.stat().st_size == 0:
                raise ValueError(f'Incomplete device SDK: missing linker stub {item}')
