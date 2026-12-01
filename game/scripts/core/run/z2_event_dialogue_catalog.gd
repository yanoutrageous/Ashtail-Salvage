extends RefCounted

# S3 v3 dialogue; prices and outcomes still come from the live event rules.
# Runtime binds source placeholders from actual quotes/facts; unknown branches stay empty.
const SOURCE_SHA256 := "6430EB2FAA0A250303E1BCF01F40E4EFC17A2773837C5C1705DBEE35C0792664"
const SOURCE_SHEET := "事件确认"
const SPEAKERS := {"information": "线报员", "shop": "店主", "savings": "储蓄机", "seal": "档案员", "mechanism": "机关", "recycle": "回收员", "relief": "店主", "first_aid": "播报", "consign": "接线员", "expand": "师傅", "compress": "机器", "trader": "旅商", "pawn": "放贷人", "shortcut": "检修工", "coil": "技师", "demine": "爆破手", "clock_in": "值班员", "recon": "侦察员", "rps": "闲客", "cage": "广播", "dice": "庄家", "altar": "祭坛"}
const OPTION_LABELS := {
	"information": {"mine_count": "听免费的消息。", "mine_locations": "标记相邻3×3的所有雷房。", "chest_locations": "标记周围5×5的宝箱房。", "exit_direction": "问最近一个出口的方向。", "leave": "先不问。"},
	"shop": {"buy": "买下【物品】。", "refresh": "换一批货。", "leave": "先不买。"},
	"savings": {"deposit": "存入黑币。", "withdraw": "取出此前的存款。", "leave": "先存着。"},
	"seal": {"use": "领一张。", "leave": "先不领。"},
	"mechanism": {"assist": "用【物品】帮一下忙。", "attempt": "暴力拆卸", "leave": "走为上计"},
	"recycle": {"take": "拿走【物品】。", "deliver": "出售现场的【物品】。", "deliver_inventory": "交付背包里的【物品】。", "leave": "先留着。"},
	"relief": {"flat": "耳边太吵了，先做个消音。", "ten_percent": "舒舒服服泡个脚。", "thirty_percent": "来次彻彻底底的全身按摩。", "leave": "下次一定，先赶路。"},
	"first_aid": {"buy": "领一张急救贴。", "leave": "先不领。"},
	"consign": {"consign": "把【物品】寄回去。", "leave": "算了，我自己背。"},
	"expand": {"expand": "行，帮我改改。", "leave": "先凑合背着吧。"},
	"compress": {"compress": "把这两件塞进去。", "leave": "还是拿出来吧。"},
	"trader": {"sell": "出售【物品】。", "leave": "算了，我再留留。"},
	"pawn": {"pawn": "押上【物品】。", "leave": "算了，东西自己留着。"},
	"shortcut": {"travel": "往【方向】钻过去。", "leave": "算了，我还是走正门吧。"},
	"coil": {"calibrate": "调一下试试。", "leave": "算了，我自己找。"},
	"demine": {"detonate": "就炸【方向】那面旗。", "leave": "等等，我再算算。"},
	"clock_in": {"register": "行，开工。", "claim": "领这趟的工钱。", "leave": "我再找找别的活。"},
	"recon": {"recon_3": "先看近处。", "recon_5": "周围多扫一点。", "recon_7": "直接开到最远。", "leave": "先不用。"},
	"rps": {"rock": "石头！", "paper": "布！", "scissors": "剪刀！", "leave": "等会儿再来。"},
	"dice": {"roll": "押20黑币，试一把。", "roll_again": "再押20黑币，就最后一把。", "leave": "我就看看。", "leave_after_roll": "不玩了，走人。"},
	"altar": {"offer": "献祭，拿走供品。", "assist": "先交【物品】。", "leave": "手收回来，先不献。"},
}
const FRAGMENTS := {
	"information.open": [{"text": "你是卖啥的？", "source_row": 13, "speaker": "玩家"}, {"text": "问那么难听干嘛，这叫提供情报！来，我可以免费给你一点点情报，你也可以稍微加点价，来搞点更加狠的情报！", "source_row": 13, "speaker": "线报员"}],
	"information.discount": [{"text": "哦？你以前也是这行的？同行都是朋友，这次给你便宜点！", "source_row": 14, "speaker": "线报员"}],
	"information.free": [{"text": "就这么点东西了，别把我话套完了。", "source_row": 16, "speaker": "线报员"}],
	"information.paid": [{"text": "感谢老板，老板大气！", "source_row": 20, "speaker": "线报员"}],
	"information.revisit": [{"text": "我这真没东西了，你去问问别人吧，别逮着我一个人薅了！", "source_row": 22, "speaker": "线报员"}],
	"shop.open": [{"text": "你这是地下商铺吗？", "source_row": 35, "speaker": "玩家"}, {"text": "包的！你别看这地下偏，我这的东西都是正品！童叟无欺如假包换！", "source_row": 35, "speaker": "店主"}, {"text": "看看有些啥？", "source_row": 35, "speaker": "玩家"}, {"text": "好嘞老板！自己挑！我这存货够，但你搬空了我可要收点跑腿费的哦！", "source_row": 35, "speaker": "店主"}],
	"shop.stock": [{"text": "上次的货还没人买呢，你看看当不当回头客？", "source_row": 39, "speaker": "店主"}],
	"shop.empty": [{"text": "这回真搬空啦？再添【本次刷新费用】黑币跑腿费，我给你换一批！", "source_row": 39, "speaker": "店主"}],
	"shop.refresh": [{"text": "好嘞好嘞，新东西来咯，你看看合不合你口味？", "source_row": 38, "speaker": "店主"}],
	"savings.open": [{"text": "你是？", "source_row": 51, "speaker": "玩家"}, {"text": "窝…似…银行喵！翻…因…存款…喵！qnq", "source_row": 51, "speaker": "储蓄机"}, {"text": "？", "source_row": 51, "speaker": "玩家"}, {"text": "保证…不骗泥！Qwq泥…再碰到窝...可以…取出来的！", "source_row": 51, "speaker": "储蓄机"}],
	"savings.deposit": [{"text": "蟹蟹喵！蟹蟹喵！蟹蟹喵！蟹蟹喵！…", "source_row": 53, "speaker": "储蓄机"}, {"text": "（好像只会一直重复了）", "source_row": 53, "speaker": "玩家"}],
	"savings.thanks": [{"text": "蟹蟹喵！蟹蟹喵！蟹蟹喵！蟹蟹喵！…", "source_row": 53, "speaker": "储蓄机"}],
	"savings.same": [{"text": "（怎么还在重复...）", "source_row": 54, "speaker": "玩家"}],
	"savings.pending": [{"text": "啊！主银泥…上次存了【存款数】…药取出来喵？", "source_row": 54, "speaker": "储蓄机"}],
	"savings.withdraw": [{"text": "这储蓄机魔了。", "source_row": 54, "speaker": "玩家"}],
	"seal.open": [{"text": "你这是干嘛的？", "source_row": 66, "speaker": "玩家"}, {"text": "这里是封条柜，用于进行风险规避", "source_row": 66, "speaker": "档案员"}, {"text": "有什么要注意的？", "source_row": 66, "speaker": "玩家"}, {"text": "默认使用，您拿到后立即生效，不许耍赖，不许反悔。", "source_row": 66, "speaker": "档案员"}],
	"seal.discount": [{"text": "（档案员翻了翻登记簿。）", "source_row": 67}, {"text": "您以前登记过类似业务？您该走老客户路线", "source_row": 67, "speaker": "档案员"}],
	"seal.done": [{"text": "感谢您的到来，欢迎下次光临。", "source_row": 69, "speaker": "档案员"}, {"text": "（就这一张，他还是等我点了点头。）", "source_row": 69, "speaker": "玩家"}],
	"seal.revisit": [{"text": "您已申请过该业务。", "source_row": 70, "speaker": "档案员"}, {"text": "我想再——", "source_row": 70, "speaker": "玩家"}, {"text": "您已申请过该业务。", "source_row": 70, "speaker": "档案员"}, {"text": "就不能再通融下？", "source_row": 70, "speaker": "玩家"}, {"text": "您已申请过该业务。", "source_row": 70, "speaker": "档案员"}],
	"mechanism.electric": [{"text": "（柜门贴着“已断电，可安全操作”。拉手上跳过一道火花。）", "source_row": 82}, {"text": "叽里咕噜说什么呢，我来看看。", "source_row": 82, "speaker": "玩家"}],
	"mechanism.mechanical": [{"text": "（刻度停在【门槛】。告示上写着“请勿强行拆卸”，下面有人补了一句“否则打不开”。）", "source_row": 85}],
	"mechanism.electric_done": [{"text": "那张安全告示掉了下来。", "source_row": 84}],
	"mechanism.win": [{"text": "啊哈，就是这个！", "source_row": 87, "speaker": "玩家"}],
	"mechanism.loss": [{"text": "（拉杆猛地弹回，夹住了手指。）", "source_row": 88}, {"text": "嘶——", "source_row": 88, "speaker": "玩家"}],
	"mechanism.revisit": [{"text": "（隔层已经取空，或卡扣彻底咬死。装置没有新的反应。）", "source_row": 89}],
	"recycle.open": [{"text": "这东西怎么放在外面？", "source_row": 101, "speaker": "玩家"}, {"text": "垃圾堆里清出来的，你用得上就拿走，反正不用白不用了。", "source_row": 101, "speaker": "回收员"}, {"text": "真的实在确实一定用不上呢？", "source_row": 101, "speaker": "玩家"}, {"text": "（眼珠子转一下）那我可以勉强回收下，单独计价哦，你包里同类的也可以拿出来看看。", "source_row": 101, "speaker": "回收员"}],
	"recycle.take": [{"text": "好吧，那你自己拿稳咯，小心这垃圾边上有毛刺。", "source_row": 103, "speaker": "回收员"}],
	"recycle.deliver": [{"text": "（老人翻看了一下材料，在账本上记了一笔。）", "source_row": 104}, {"text": "好嘞！【报价】，记上了，剩下的路你自己小心！", "source_row": 104, "speaker": "回收员"}],
	"recycle.revisit": [{"text": "还没走远啊。你那一单结好了，放心。", "source_row": 105, "speaker": "回收员"}],
	"relief.open": [{"text": "哟，看你这脚步飘的，走了很久吧？先坐。", "source_row": 117, "speaker": "店主"}, {"text": "我还赶着找出口呢。", "source_row": 117, "speaker": "玩家"}, {"text": "急啥，出口又跑不了。水都热着呢，想歇哪一种？", "source_row": 117, "speaker": "店主"}],
	"relief.flat": [{"text": "（阀门拧紧，耳边那阵尖响终于停了。）", "source_row": 119}, {"text": "嗯，这下能听见人说话了。", "source_row": 119, "speaker": "店主"}, {"text": "……你顺手把背景音也关了吗？", "source_row": 119, "speaker": "玩家"}],
	"relief.ten_percent": [{"text": "（热水漫过脚背，差点舒服得不想走了。）", "source_row": 120}, {"text": "慢点起，地滑。", "source_row": 120, "speaker": "店主"}],
	"relief.thirty_percent": [{"text": "这里有点——嘶！你这是按摩还是正骨啊？", "source_row": 121, "speaker": "玩家"}, {"text": "别憋气，对，就这样……松开了。", "source_row": 121, "speaker": "店主"}],
	"relief.revisit": [{"text": "又转回来啦？这趟的服务做完了，想白蹭会儿板凳倒也行。", "source_row": 122, "speaker": "店主"}],
	"first_aid.open": [{"text": "欢迎使用自助急救柜。", "source_row": 134, "speaker": "播报"}],
	"first_aid.normal": [{"text": "欢迎使用自助急救柜。急救贴，【当前价格】黑币。", "source_row": 134, "speaker": "播报"}, {"text": "有优惠吗？", "source_row": 134, "speaker": "玩家"}, {"text": "检测到您还挺精神的。祝您身体健康。", "source_row": 134, "speaker": "播报"}],
	"first_aid.emergency": [{"text": "（红灯突然亮起，警报尖响。）", "source_row": 135}, {"text": "检测到高压力！应急价【当前价格】黑币，领用增加【增压】点基础压力，请保持冷静！", "source_row": 135, "speaker": "播报"}, {"text": "你把警报关了我立刻冷静。", "source_row": 135, "speaker": "玩家"}],
	"first_aid.done": [{"text": "（急救贴落进托盘。）", "source_row": 137}, {"text": "发放完成。祝您早日康复。", "source_row": 137, "speaker": "播报"}],
	"first_aid.revisit": [{"text": "本次已领用，请勿拍打机身。", "source_row": 138, "speaker": "播报"}, {"text": "（取物口缓缓合上了。）", "source_row": 138}],
	"consign.open": [{"text": "喂？寄东西吗？8黑币起，20重以内！", "source_row": 150, "speaker": "接线员"}, {"text": "这管子真通地上？", "source_row": 150, "speaker": "玩家"}, {"text": "包的！名字写清、东西放稳，别把手伸进去啊！", "source_row": 150, "speaker": "接线员"}],
	"consign.done": [{"text": "（包裹“嗖”地被吸进管道。）", "source_row": 152}, {"text": "收到了！回头进你仓库！下一个——", "source_row": 152, "speaker": "接线员"}, {"text": "这儿就我一个。", "source_row": 152, "speaker": "玩家"}, {"text": "那我先摸会儿鱼！", "source_row": 152, "speaker": "接线员"}],
	"consign.revisit": [{"text": "早送走了！别往里探头，管道里还有东西过呢！", "source_row": 153, "speaker": "接线员"}],
	"expand.open": [{"text": "（师傅捏了捏背包扣，直皱眉。）", "source_row": 165}, {"text": "你再往里塞两件，扣子就先替你撤离了。", "source_row": 165, "speaker": "师傅"}, {"text": "那还能修不？", "source_row": 165, "speaker": "玩家"}, {"text": "8黑币。换套好扣具，多给你撑20点。", "source_row": 165, "speaker": "师傅"}],
	"expand.done": [{"text": "拎起来试试。", "source_row": 167, "speaker": "师傅"}, {"text": "（你掂了掂背包，扣具咬得死紧。）", "source_row": 167}, {"text": "线头藏好了，别手欠自己乱剪。", "source_row": 167, "speaker": "师傅"}],
	"expand.revisit": [{"text": "（师傅扫了一眼刚换的扣具。）", "source_row": 168}, {"text": "我认得自己的活，这包改过了。", "source_row": 168, "speaker": "师傅"}],
	"compress.open": [{"text": "请投入两件一级藏品。可能产出的物品见右侧清单。", "source_row": 180, "speaker": "机器"}, {"text": "我能挑成品吗？", "source_row": 180, "speaker": "玩家"}, {"text": "不设自选，但可以挑原料。", "source_row": 180, "speaker": "机器"}, {"text": "……听着怎么有点耳熟。", "source_row": 180, "speaker": "玩家"}],
	"compress.done": [{"text": "（压板落下，出料口吐出【产物】。）", "source_row": 182}, {"text": "操作成功完成。", "source_row": 182, "speaker": "机器"}, {"text": "好歹没压扁……", "source_row": 182, "speaker": "玩家"}],
	"compress.revisit": [{"text": "今日任务已完成。", "source_row": 183, "speaker": "机器"}, {"text": "那明天呢？", "source_row": 183, "speaker": "玩家"}, {"text": "未安装日历组件。", "source_row": 183, "speaker": "机器"}],
	"trader.open": [{"text": "包挺沉啊，挑一件让我看看？", "source_row": 196, "speaker": "旅商"}, {"text": "还没说卖呢，你就先笑上了。", "source_row": 196, "speaker": "玩家"}, {"text": "迎客嘛，你肯出货我才有得赚。用不上的补给也收。", "source_row": 196, "speaker": "旅商"}],
	"trader.done": [{"text": "货收下，账记好。你轻装，我小赚，咱俩都有光明的未来。", "source_row": 201, "speaker": "旅商"}],
	"trader.revisit": [{"text": "刚结完就回头，舍不得货啦？这单结清了，别惦记了。", "source_row": 202, "speaker": "旅商"}],
	"pawn.open": [{"text": "手头紧？押一件估值21以上的东西，先拿12黑币。", "source_row": 214, "speaker": "放贷人"}, {"text": "回来还多少？", "source_row": 214, "speaker": "玩家"}, {"text": "16黑币。", "source_row": 214, "speaker": "放贷人"}, {"text": "借12还16，你可真敢开口啊。", "source_row": 214, "speaker": "玩家"}, {"text": "地下不走征信，急用钱嘛，讲究一个你情我愿。", "source_row": 214, "speaker": "放贷人"}],
	"pawn.done": [{"text": "12黑币，点清。成功撤离且够16黑币，东西原样还你；不够的话，就算你慷慨捐赠了。", "source_row": 216, "speaker": "放贷人"}, {"text": "（他把押品轻手轻脚锁进了柜子。）", "source_row": 216}],
	"pawn.revisit": [{"text": "放心，押品锁得好好的。祝你一路顺风，千万别忘带钱回来赎。", "source_row": 217, "speaker": "放贷人"}],
	"shortcut.open": [{"text": "亮灯的口子能钻，6黑币。", "source_row": 229, "speaker": "检修工"}, {"text": "通哪儿啊？", "source_row": 229, "speaker": "玩家"}, {"text": "（他朝门边的方向牌努了努嘴。）", "source_row": 229}, {"text": "标那儿了。钻过去记得低头，前头磕哭两个了。", "source_row": 229, "speaker": "检修工"}],
	"shortcut.arrive": [{"text": "（你猫着腰钻出窄道，头顶正好擦过一根横梁。这里已是【方向】的房间。）", "source_row": 231}],
	"shortcut.revisit": [{"text": "（检修盖扣着，灯已经灭了。）", "source_row": 232}, {"text": "封口了，这趟近路走完了。", "source_row": 232, "speaker": "检修工"}],
	"coil.open": [{"text": "别动，刚好调到这儿……成了！你来得正好。", "source_row": 244, "speaker": "技师"}, {"text": "这玩意干嘛的？", "source_row": 244, "speaker": "玩家"}, {"text": "拾料线圈！花5黑币校准一下，下次搜普通房能多勾出一件东西，真不是智商税！", "source_row": 244, "speaker": "技师"}],
	"coil.calibrate": [{"text": "（线圈“嘀”地响了一声，居然没冒烟。）", "source_row": 246}, {"text": "好了！下次搜房多扫扫缝隙，看看能勾出啥。", "source_row": 246, "speaker": "技师"}],
	"coil.pending": [{"text": "灯还亮着呢，上次调的还没用完。快去试一间，回来告诉我手感！", "source_row": 247, "speaker": "技师"}],
	"coil.revisit": [{"text": "勾到什么了？", "source_row": 248, "speaker": "技师"}, {"text": "（你还没开口，他已经自顾自在记事本上写了个“大获成功”。）", "source_row": 248}, {"text": "这台用完了，碰见别台再试试。", "source_row": 248, "speaker": "技师"}],
	"demine.open": [{"text": "7黑币一发，指个插旗的邻房，我给你远程点了。", "source_row": 260, "speaker": "爆破手"}, {"text": "打空了也收钱？", "source_row": 260, "speaker": "玩家"}, {"text": "炸药又退不了货。算准了再指，别盲猜。", "source_row": 260, "speaker": "爆破手"}],
	"demine.hit": [{"text": "捂耳朵。", "source_row": 262, "speaker": "爆破手"}, {"text": "（远处传来闷爆。）", "source_row": 262}, {"text": "清了。", "source_row": 262, "speaker": "爆破手"}],
	"demine.miss": [{"text": "（管道传回一声空响。）", "source_row": 263}, {"text": "没雷。花7黑币听了个响，下次插旗记清点。", "source_row": 263, "speaker": "爆破手"}],
	"demine.revisit": [{"text": "这台就一发，打完收工了。", "source_row": 264, "speaker": "爆破手"}],
	"clock_in.open": [{"text": "（值班员慢吞吞从登记簿上抬起脸。）", "source_row": 276}, {"text": "接活吗？走3间新房给12黑币，开工先交4黑币。", "source_row": 276, "speaker": "值班员"}, {"text": "干活还得先付费上班？", "source_row": 276, "speaker": "玩家"}, {"text": "我上岗那会儿也这么问过。", "source_row": 276, "speaker": "值班员"}],
	"clock_in.register": [{"text": "章盖好了。走满3间新房，找个打卡处结账就行，别非得回来吵我。", "source_row": 278, "speaker": "值班员"}],
	"clock_in.progress": [{"text": "还差【剩余房间数】间。", "source_row": 279, "speaker": "值班员"}, {"text": "（说完他又盯起了墙上的钟。）", "source_row": 279}],
	"clock_in.claim": [{"text": "3间，齐活。12黑币工钱。", "source_row": 280, "speaker": "办事人"}, {"text": "（工单被盖上“已结清”。）", "source_row": 280}],
	"clock_in.revisit": [{"text": "你下班了？", "source_row": 281, "speaker": "值班员"}, {"text": "算是吧。", "source_row": 281, "speaker": "玩家"}, {"text": "……真好啊。", "source_row": 281, "speaker": "值班员"}],
	"recon.open": [{"text": "10黑币扫3×3，30黑币扫5×5，70黑币直接扫7×7，以这儿为中心。", "source_row": 293, "speaker": "侦察员"}, {"text": "扫出来的准吗？", "source_row": 293, "speaker": "玩家"}, {"text": "范围内包准。至于范围外有没有雷，那是另外的价钱。", "source_row": 293, "speaker": "侦察员"}],
	"recon.done": [{"text": "【范围】扫完了，雷位都在图上。", "source_row": 295, "speaker": "侦察员"}, {"text": "（他又核对了一遍屏幕，才收起探头。）", "source_row": 295}],
	"recon.revisit": [{"text": "这屋的扫描做完了，自己照着图走就行。", "source_row": 296, "speaker": "侦察员"}],
	"rps.open": [{"text": "来猜拳不？三局两胜，你赢我给钱。", "source_row": 308, "speaker": "闲客"}, {"text": "那我输了呢？", "source_row": 308, "speaker": "玩家"}, {"text": "不要钱，陪我玩会儿就行。上一个路过的以为我搞诈骗，扭头就跑。", "source_row": 308, "speaker": "闲客"}],
	"rps.tie": [{"text": "又一样？咱俩还挺有默契，再来。", "source_row": 310, "speaker": "闲客"}],
	"rps.win": [{"text": "刚才手滑了……行吧，算你一分。", "source_row": 311, "speaker": "闲客"}],
	"rps.loss": [{"text": "我就知道！看见没，这叫心理博弈！", "source_row": 312, "speaker": "闲客"}],
	"rps.match_win": [{"text": "愿赌服输，【奖金】黑币拿走。", "source_row": 313, "speaker": "闲客"}, {"text": "（他掏钱很快，嘴上还在嘀咕。）", "source_row": 313}, {"text": "下回可没这么容易了。", "source_row": 313, "speaker": "闲客"}],
	"rps.match_loss": [{"text": "我去终于赢了！哈哈，钱留着吧，陪我玩就够了。", "source_row": 314, "speaker": "闲客"}],
	"rps.pending": [{"text": "回来啦！【玩家比分】比【对手比分】，我记着呢，接着来？", "source_row": 315, "speaker": "闲客"}],
	"cage.ready": [{"text": "欢迎本场选手入场！请现场观众给予掌声！", "source_row": 329, "speaker": "广播"}],
	"cage.open328": [{"text": "（你刚跨过门槛，身后的铁闸“哐当”落了下来。）", "source_row": 328}, {"text": "等会儿，我是不是走错门——", "source_row": 328, "speaker": "玩家"}],
	"cage.open329": [{"text": "欢迎本场选手入场！请现场观众给予掌声！", "source_row": 329, "speaker": "广播"}, {"text": "哪儿来的观众？！而且我也没报名啊！", "source_row": 329, "speaker": "玩家"}, {"text": "您迈进左脚时已自动勾选同意参赛。感谢配合。", "source_row": 329, "speaker": "广播"}],
	"cage.open330": [{"text": "（另一头的笼门缓缓抬起。）", "source_row": 330}, {"text": "对手已经准备好了。", "source_row": 330, "speaker": "广播"}, {"text": "你怎么也不问问我准没准备好？！", "source_row": 330, "speaker": "玩家"}],
	"cage.open331": [{"text": "有意见请在赛后提交申诉。现在，比赛开始！", "source_row": 331, "speaker": "广播"}, {"text": "（怪物出笼。）", "source_row": 331}],
	"cage.win": [{"text": "本场胜者产生！准予离场，欢迎下次光临！", "source_row": 332, "speaker": "广播"}, {"text": "（铁闸缓缓升起。）", "source_row": 332}, {"text": "下辈子都不来了……", "source_row": 332, "speaker": "玩家"}],
	"cage.loss": [{"text": "本场结束，请保洁进场，下一位候场。", "source_row": 333, "speaker": "广播"}],
	"cage.revisit": [{"text": "本场已结清。", "source_row": 334, "speaker": "广播"}, {"text": "求你别再欢迎我了。", "source_row": 334, "speaker": "玩家"}],
	"dice.open": [{"text": "来一把不？20黑币起。5点净赢20，6点净赢60。", "source_row": 347, "speaker": "庄家"}, {"text": "1到4点就归你？", "source_row": 347, "speaker": "玩家"}, {"text": "那叫概率的魅力。规矩都在桌上写着呢，绝不坑人。", "source_row": 347, "speaker": "庄家"}],
	"dice.loss": [{"text": "【点数】点。哎，就差一点运气。", "source_row": 349, "speaker": "庄家"}, {"text": "（他麻利地把黑币扒拉到自己这边。）", "source_row": 349}],
	"dice.invite": [{"text": "手气刚起来怎么能走？垫一把刚好出大货，再来把回个本嘛！", "source_row": 350, "speaker": "庄家"}],
	"dice.win5": [{"text": "5点！本钱退你，再添20黑币。我说什么来着，手气到了吧？", "source_row": 351, "speaker": "庄家"}],
	"dice.win6": [{"text": "六……真6点啊。行，押的退你，再给60黑币。", "source_row": 352, "speaker": "庄家"}, {"text": "（他的笑明显僵了一下。）", "source_row": 352}],
	"dice.pending": [{"text": "来来来，换个盅，换换运！", "source_row": 354, "speaker": "庄家"}, {"text": "（他低头收钱的工夫，袖口飞快从骰子上扫了过去。）", "source_row": 354}],
	"dice.revisit": [{"text": "（庄家一把扣住骰盅，笑着把凳子往回一收。）", "source_row": 355}, {"text": "三把封顶。留点手气，下回使。", "source_row": 355, "speaker": "庄家"}],
	"altar.open": [{"text": "（石面亮起“奉血，取物”四个字，刻痕下渗出一滴暗红。）", "source_row": 367}, {"text": "倒是直白。", "source_row": 367, "speaker": "玩家"}],
	"altar.offer": [{"text": "（【供品】浮在台沿。血滴旁显出【耗血】生命，另一侧落着【黑币数】黑币。）", "source_row": 368}],
	"altar.done": [{"text": "（血沿刻痕渗进石面，台沿的【供品】缓缓落下。）", "source_row": 370}, {"text": "嘶……东西倒是真给。", "source_row": 370, "speaker": "玩家"}],
	"altar.next": [{"text": "（下一道刻痕亮起。新的供品从暗处浮现，要的血也涨价了。）", "source_row": 371}],
	"altar.revisit": [{"text": "（最后一道光熄灭。不管再碰哪里，石面都冰冷如初。）", "source_row": 372}],
}

static func project(event: String, state: Dictionary, hints: Dictionary = {}) -> Dictionary:
	if not SPEAKERS.has(event):
		return {}
	var keys: Array = [event + ".open"]
	var values := _view_values(state, hints)
	var complete := bool(state.get("completed", false))
	if complete:
		keys = [event + ".revisit"]
	match event:
		"information":
			if not complete and hints.get("information_discount", false):
				keys.append("information.discount")
		"shop":
			if hints.get("returning", false) or state.get("stage_awarded", false):
				var remaining: Array = state.get("offers", []).filter(func(offer: Dictionary) -> bool: return not offer.get("sold", false))
				keys = ["shop.empty" if remaining.is_empty() else "shop.stock"]
		"savings":
			var pending: Dictionary = hints.get("savings_pending", {})
			if complete:
				keys = ["savings.withdraw"] if state.get("last_result", {}).get("option_id", "") == "withdraw" else ["savings.thanks", "savings.same"]
			elif not pending.is_empty() and str(pending.get("room_key", "")) != str(state.get("room_key", "")):
				keys = ["savings.pending"]
		"seal":
			if not complete and hints.get("seal_discount", false):
				keys.append("seal.discount")
		"first_aid":
			if not complete and not state.get("requires_prepare", false):
				var quote := _quoted_option(state, "buy")
				if quote.has("fee_black"):
					var pressure := int(quote.get("reward", {}).get("base_pressure", 0))
					keys = ["first_aid.emergency" if pressure > 0 else "first_aid.normal"]
					values["当前价格"] = str(quote.fee_black)
					values["增压"] = str(pressure)
		"mechanism":
			if not complete:
				keys = ["mechanism.electric" if state.get("variant", "") == "electric" else "mechanism.mechanical"]
		"coil":
			if not complete and str(state.get("pending", {}).get("room_id", "")) == str(state.get("room_key", "")):
				keys = ["coil.pending"]
		"clock_in":
			var contract: Dictionary = state.get("contract", {})
			if not contract.is_empty():
				keys = ["clock_in.revisit"] if contract.get("claimed", false) else (["clock_in.progress"] if contract.get("new_rooms", {}).size() < 3 else [])
		"rps":
			if complete:
				keys = [] # No completed revisit dialogue in S3. Keep actual summary.
			elif not state.get("rounds", []).is_empty():
				keys = ["rps.pending"]
		"cage":
			if state.get("challenge_available", false):
				keys = ["cage.ready"]
			elif not complete:
				keys = ["cage.open328", "cage.open329", "cage.open330", "cage.open331"]
		"dice":
			if not complete and not state.get("rounds", []).is_empty():
				keys = ["dice.pending"]
		"altar":
			if not complete:
				keys = ["altar.next" if int(state.get("offer_count", 0)) > 0 else "altar.open"]
				if not state.get("requires_prepare", false):
					keys.append("altar.offer")
	return {"speaker": SPEAKERS[event], "dialogue": _render(keys, values),
		"dialogue_source": {"id": "S3", "sheet": SOURCE_SHEET, "sha256": SOURCE_SHA256, "fragments": keys}}


static func response(event: String, action: String, facts: Dictionary, state: Dictionary) -> Array:
	var keys: Array = []
	match event:
		"information": keys = ["information.free" if action == "mine_count" else "information.paid"]
		"shop": keys = ["shop.refresh"] if action == "refresh" else []
		"savings": keys = ["savings.deposit" if action == "deposit" else "savings.withdraw"]
		"seal": keys = ["seal.done"]
		"relief": keys = ["relief." + action]
		"first_aid", "consign", "expand", "compress", "trader", "pawn", "recon": keys = [event + ".done"]
		"shortcut": keys = ["shortcut.arrive"] if action == "travel" else []
		"mechanism":
			if facts.has("success"):
				keys = ["mechanism.loss" if not facts.success else ("mechanism.electric_done" if facts.get("mechanism_variant", state.get("variant", "")) == "electric" else "mechanism.win")]
		"recycle": keys = ["recycle." + str(facts.get("operation", ""))]
		"coil": keys = ["coil.calibrate"] if action == "calibrate" else []
		"demine": keys = ["demine.hit" if facts.get("hit", false) else "demine.miss"]
		"clock_in": keys = ["clock_in." + action]
		"rps": keys = ["rps.match_win" if facts.match_win else "rps.match_loss"] if facts.has("match_win") else ["rps." + str(facts.get("outcome", ""))]
		"cage": keys = ["cage.win" if facts.win else "cage.loss"] if facts.has("win") else []
		"dice":
			keys = ["dice.win%d" % int(facts.get("face", 0))] if facts.get("win", false) else ["dice.loss"]
			if not facts.get("win", false) and int(facts.get("round", 0)) < 3:
				keys.append("dice.invite")
		"altar": keys = ["altar.done"] if action == "offer" else []
	var values := {}
	for pair in [["报价", "safe_income"], ["奖金", "black_income_gross"], ["点数", "face"]]:
		if facts.has(pair[1]):
			values[pair[0]] = str(facts[pair[1]])
	var item: Dictionary = facts.get("delivery", facts.get("output", {}))
	if item.has("display_name"):
		values["产物"] = str(item.display_name)
	if facts.has("direction_label"):
		values["方向"] = str(facts.direction_label)
	var altar_items: Array = facts.get("items", [])
	if event == "altar" and not altar_items.is_empty():
		values["供品"] = str(altar_items[0].get("display_name", "供品"))
	if facts.has("scan_size"):
		values["范围"] = "%d×%d" % [int(facts.scan_size), int(facts.scan_size)]
	return _render(keys, values)


static func _view_values(state: Dictionary, hints: Dictionary) -> Dictionary:
	var values := {"可用口数": str(state.get("targets", []).size()),
		"玩家比分": str(state.get("wins", 0)), "对手比分": str(state.get("losses", 0))}
	var pending: Dictionary = hints.get("savings_pending", {})
	if pending.has("principal"):
		values["存款数"] = str(pending.principal)
	if state.has("contract"):
		values["剩余房间数"] = str(maxi(0, 3 - state.contract.get("new_rooms", {}).size()))
	if not state.get("requires_prepare", false):
		for pair in [["门槛", "threshold"], ["黑币数", "black_reward"], ["耗血", "hp_cost"]]:
			if state.has(pair[1]):
				values[pair[0]] = str(state[pair[1]])
		var names: Array[String] = []
		for item: Dictionary in state.get("rewards", []):
			if item.has("display_name"):
				names.append(str(item.display_name))
		if not names.is_empty():
			values["供品"] = "、".join(names)
		for option: Dictionary in state.get("options", []):
			if str(option.get("id", "")) == "refresh" and option.get("player_cost", {}).has("amount"):
				values["本次刷新费用"] = str(option.player_cost.amount)
	return values


static func _quoted_option(state: Dictionary, action: String) -> Dictionary:
	for option: Dictionary in state.get("quote", {}).get("options", []):
		if str(option.get("id", option.get("option_id", ""))) == action:
			return option
	return {}


static func _render(keys: Array, values: Dictionary) -> Array:
	var lines: Array = []
	for key: String in keys:
		for original: Dictionary in FRAGMENTS.get(key, []):
			var line := original.duplicate(true)
			for token: String in values:
				line.text = str(line.text).replace("【" + token + "】", str(values[token]))
			# Never invent a value or leave a source-template instruction in the UI.
			if not str(line.text).contains("【"):
				lines.append(line)
	return lines
