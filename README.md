# 基于二维 FFT 的图像频谱数字水印

《电子信息虚拟仿真》课程综合设计，I 题。将学号 **24041827** 写入杭州电子科技大学校徽图像的频域，在 LCD 上切换观察原图、含水印图、两者频谱与差值。这里的“隐藏”指正常观看图像时学号不直接显示；切换到频谱和局部放大视图后可以观察到字形。

## 设计思路

```mermaid
flowchart LR
    A[彩色校徽素材] --> B[Python 提取色阶与 64×64 亮度块]
    B --> C[C++ 二维频域嵌入学号]
    C --> D[逆变换与像素量化]
    D --> E[HEX 图像数据 / FPGA ROM]
    E --> F[Verilog 行列 64 点 FFT]
    F --> G[LCD 频谱、差值及局部放大]
    E --> H[LCD 原图与含水印图]
```

- **素材准备**：`prepare_art.py` 将校徽缩放至 384×384，生成抗锯齿色阶 `detail.hex` 和供频域处理的 64×64 块数据 `mask.txt`。
- **离线嵌入**：`generate.cpp` 对 64×64 蓝色分量数据做二维变换，在选定的频率点按 3×5 点阵写入“24041827”，对共轭位置同步处理以保证逆变换后仍为实数图像。经过空间域幅度约束与迭代，再量化生成 `pixels.hex`；程序还检查量化后的频谱字形误码。
- **板上计算**：`fft_engine.v` 使用行、列两轮 64 点基 2 FFT 计算原图或含水印图的频谱；`lcd_display.v` 按模式读出图像、频谱并组织显示，`lcd_driver.v` 产生 LCD 时序。水印写入发生在 C++ 预处理阶段，FPGA 上执行的是频谱计算与交互展示。

## 操作

按键用于选择显示画面，按一下即保持该画面；逻辑开关用于辅助调节。远程平台按键 A0～A5 接入工程的 `buttons[0]`～`buttons[5]`，逻辑开关 B0～B7 接入 `key[0]`～`key[7]`。

| 输入 | 画面或作用 |
| --- | --- |
| A0 | 原图 |
| A1 | 含学号水印图 |
| A2 | 原图蓝色分量频谱 |
| A3 | 含水印图频谱 |
| A4 | 嵌入前后差值的放大显示 |
| A5 | 学号所在频段的局部放大 |
| B1:B0 | 改变时在原图、含水印图、原图频谱、含水印频谱四种画面间切换 |
| B2 | 降低画面亮度，适应摄像头曝光 |
| B3、B4 | 分别调节水平和垂直方向；两者均为 0 时进行默认的 180° 方向补偿 |

## 文件结构与复现

| 路径 | 内容 |
| --- | --- |
| `quartus/HDU_FFT_Orient.qpf` | Quartus 工程入口；目标器件 EP4CE40U19A7 |
| `quartus/*.v`、`quartus/pll.qip`、`quartus/timing.sdc` | 顶层、显示控制、FFT、PLL 与时序约束 |
| `quartus/*.hex`、`quartus/mask.txt`、`quartus/emblem.png` | 预生成的 ROM 数据、频域输入和素材 |
| `quartus/prepare_art.py`、`quartus/generate.cpp` | 图像预处理和水印数据生成源码 |
| `quartus/output_files/HDU_FFT_Orient.sof` | 已编译的远程平台下载文件 |
| `docs/实验报告.docx` | 设计、实现、结果及改进过程 |
| `demo/综合设计演示.mp4` | 远程平台演示视频（为便于 GitHub 存放重新编码） |

用 Quartus Prime 18.1 打开 `quartus/HDU_FFT_Orient.qpf` 可重新综合；也可直接向对应实验板下载所附 `.sof`。若要重新生成图像数据，在 `quartus/` 下先安装 Python 的 Pillow 和 NumPy，执行 `python prepare_art.py`，再用支持 C++17 的编译器编译、运行 `generate.cpp`。重新生成 ROM 数据后须重新编译 Quartus 工程。完整综合包含大块图像 ROM 和 FFT 运算，可能耗时较长。

> 平台摄像头会受到 LCD 背光、曝光和安装方向影响；演示视频中的亮度与颜色不等于图像数据的原始像素值。
