const routes = {
  lake: {
    title: "太湖 · 湖滨到山前", water: "太 湖",
    source: "https://wlt.jiangsu.gov.cn/picture/0/cy21.pdf",
    stops: [
      { id:"wetland", name:"湖滨湿地公园", query:"苏州太湖湖滨国家湿地公园", x:22, y:71, desc:"从吴中太湖湖滨国家湿地公园开始认识这段湖岸。把想去的入口记在这里，下一次就能找到同一个起点。" },
      { id:"xintiandi", name:"太湖新天地", x:51, y:47, desc:"把太湖新天地作为湖岸行程的中间站。可以收下喜欢的看湖角度，再决定是否继续去山前。" },
      { id:"yuyang", name:"渔洋山", x:78, y:27, desc:"把渔洋山景区作为湖岸段的终点。若计划登山，可单独安排山上的行程和停留时间。" }
    ]
  },
  town: {
    title:"古城 · 平江河街", water:"平 江 河",
    source:"https://fg.suzhou.gov.cn/szfgw/szlj/jump_article.shtml",
    stops:[
      { id:"south", name:"平江路南口", query:"平江路与干将东路交叉口", x:26, y:73, desc:"从干将东路一侧进入平江路，沿平江河向北散步。适合用一张入口照片记录这次古城行走的起点。" },
      { id:"daru", name:"大儒巷", query:"大儒巷与平江路交叉口", x:51, y:48, desc:"走到大儒巷与平江路交会处，可以拐进横巷看看，再回到河边。想缩短行程，也可以从这里开始。" },
      { id:"north", name:"白塔东路口", query:"白塔东路与平江路交叉口", x:75, y:23, desc:"在平江路与白塔东路的交会处结束这一段。回看沿途的照片和打卡，留下最喜欢的一条巷子。" }
    ]
  }
};
