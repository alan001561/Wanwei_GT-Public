#!/usr/bin/env python3
"""兼容入口：保留 seam_check.py 名称，实际复用 audit_tool 的校验逻辑。"""

from audit_tool import main


if __name__ == "__main__":
    raise SystemExit(main())
