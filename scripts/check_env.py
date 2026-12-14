"""打印当前项目解释器信息。只有明确要求时才做 CUDA 运算。"""
import argparse
import platform
import sys
from importlib.util import find_spec

parser = argparse.ArgumentParser()
parser.add_argument("--require-cuda", action="store_true")
args = parser.parse_args()
print("Python", platform.python_version())
print("executable", sys.executable)
print("platform", platform.system(), platform.machine())

if find_spec("torch") is None:
    if args.require_cuda:
        sys.exit("需要 GPU 测试，但当前项目未安装 PyTorch")
    print("PyTorch 未安装，标准库练习可以继续")
else:
    import torch

    print("PyTorch", torch.__version__)
    print("PyTorch CUDA build", torch.version.cuda)
    print("CUDA available", torch.cuda.is_available())
    if args.require_cuda:
        if not torch.cuda.is_available():
            sys.exit("当前项目看不到可用的 CUDA 设备")
        print("GPU", torch.cuda.get_device_name(0))
        x = torch.tensor([1.0, 2.0, 3.0], device="cuda")
        result = x.square().sum().item()
        if result != 14.0:
            sys.exit(f"CUDA 计算异常，结果为 {result}")
        print("CUDA sum of squares", result)
