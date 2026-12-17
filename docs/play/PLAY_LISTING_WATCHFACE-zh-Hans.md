# Play listing - watch face, Chinese (Simplified)

Three Google Play store fields of `com.sza.tourist.watchface` for console locale `zh-CN`. English master is [PLAY_LISTING_WATCHFACE.md](PLAY_LISTING_WATCHFACE.md); only shipped watch-face behaviour is stated (no code, no permission, no network access; what the buttons and the clock style do with the Tourist app is promised only as far as this text says). Updated 2026-12-02 (TOURST-0133).

## Title

Tourist：表盘

## Short description

大号数字时间、随手腕移动的波浪、六个插槽和电量条

## Full description

Tourist Watch Face 是面向 Wear OS 6 及更高版本的数字表盘，与 Tourist 徒步工具包配套：居中大号时间、下方日期，背景是深蓝色波浪与漂浮微粒。

时间与日期
大号数字铺满表盘，下方显示星期、日期和月份。

波浪与微粒
四道波浪线缓缓拂过表盘，细小微粒在其上漂移。转动手腕时各图层按比例偏移呈现景深效果，漂移方向每小时变化一次。

常亮模式
在常亮模式下，表盘变暗为时间与日期轮廓加一道细波浪线，以节省电量。

电量条
时间上方一条细条显示手表电量：白色，25% 及以下为琥珀色，10% 及以下为红色，充电时呈带亮边的绿色。

六个按钮
六个圆形插槽（时间上方两个，下方弧线四个）可用作按钮。手表上装有 Tourist 应用时，新添加的表盘会在其中三个插槽里显示手表电量、日期和你的下一个闹钟，右上角插槽显示“屏幕已关闭”。设为电量时，插槽会上下叠放显示手表和已配对手机的电量百分比（没有手机数据时显示 --），轻按打开电量消耗与剩余时间界面。每个按钮显示什么，可在手机的 Tourist 设置中选择：Tourist 程序、实时徒步读数（日落或日出、气压计、海拔或行程距离）、系统数值或系统屏幕，或者什么都不放；也可以在手表的表盘编辑器中自行选择提供方。未选择内容的插槽不绘制任何画面。

时钟样式
在手机的 Tourist 设置中，可从 20 种字体里选择时间的字体，开启秒数显示，并设定波浪的色系。手表上的 Tourist 应用会在自己的各个界面背后重复这些波浪颜色。

打开 Tourist
轻按时间与日期可打开手表上已安装的 Tourist 应用。

隐私
表盘本身不含代码，不申请任何权限，也不收集或发送任何数据。
