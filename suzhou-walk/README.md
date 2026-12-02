# 苏州漫游 · 太湖与古城

独立开发的移动网页原型。打开同目录的 `index.html` 即可试用。在项目目录运行 `python -m http.server 8000 --bind 127.0.0.1`，也可以通过浏览器访问 `http://127.0.0.1:8000`。页面无需安装依赖或配置地图密钥。

切换路线，点选站点，选择起终站，手动打卡并添加文字或实拍。记录按路线和站点保存在当前浏览器。真实地点通过高德地图搜索链接查看。

编辑 `routes.js` 可调整站点和简介。位置字段 x、y 使用示意图的百分比。两条候选线目前只表达站点顺序，实走轨迹、入口、分段里程和用时有待核验。

太湖线选点参考[江苏省文旅厅资料](https://wlt.jiangsu.gov.cn/picture/0/cy21.pdf)和[苏州市湿地介绍](https://www.suzhou.gov.cn/szgjsdcszt/sdfb/202211/56778cd3d0184052b9282cde6ec8d197.shtml)。古城线参考[苏州市发改委平江路介绍](https://fg.suzhou.gov.cn/szfgw/szlj/jump_article.shtml)。
