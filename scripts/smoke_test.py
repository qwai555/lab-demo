"""用五个固定样本拟合 y = 2x + 1，练习保存配置、过程和结果。"""
import argparse
import csv
import json
import math
import time
from pathlib import Path


def train(config, out, fast):
    lr = config["learning_rate"]
    steps = config["steps"]
    delay = config["delay_seconds"]
    if not (math.isfinite(lr) and lr > 0 and isinstance(steps, int) and steps > 0):
        raise ValueError("learning_rate 必须为正数，steps 必须为正整数")
    if not (math.isfinite(delay) and delay >= 0):
        raise ValueError("delay_seconds 必须为非负数")

    samples = [(x, 2 * x + 1) for x in (-2, -1, 0, 1, 2)]
    n = len(samples)
    w = b = 0.0
    with (out / "loss.csv").open("w", newline="", encoding="utf-8") as stream:
        writer = csv.writer(stream)
        writer.writerow(["step", "mse", "w", "b"])
        for step in range(steps + 1):
            errors = [w * x + b - y for x, y in samples]
            mse = sum(e * e for e in errors) / n
            if not math.isfinite(mse):
                raise ArithmeticError("损失非有限，请检查学习率")
            print(f"step={step:02d} mse={mse:.9g} w={w:.6f} b={b:.6f}", flush=True)
            writer.writerow([step, mse, w, b])
            stream.flush()
            if step == steps:
                break
            # 在同一组参数上计算两个梯度，再同时更新。
            dw = 2 * sum(e * x for e, (x, _) in zip(errors, samples)) / n
            db = 2 * sum(errors) / n
            w -= lr * dw
            b -= lr * db
            if not fast:
                time.sleep(delay)  # 仅为练习断线重连留出时间
    return {"steps": steps, "learning_rate": lr, "mse": mse, "w": w, "b": b}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", type=Path, default=Path("configs/base.json"))
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--fast", action="store_true", help="跳过教学用等待")
    args = parser.parse_args()
    config = json.loads(args.config.read_text(encoding="utf-8"))
    args.out.mkdir(parents=True, exist_ok=True)
    # 防止重跑时把前一次的成功指标误认为本次结果。
    for name in ("config.json", "loss.csv", "metrics.json"):
        if (args.out / name).exists():
            parser.error(f"{args.out / name} 已存在，请换一个输出目录")
    (args.out / "config.json").write_text(
        json.dumps(config, indent=2) + "\n", encoding="utf-8"
    )
    metrics = train(config, args.out, args.fast)
    (args.out / "metrics.json").write_text(
        json.dumps(metrics, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main()
