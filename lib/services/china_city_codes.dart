import 'dart:math' as math;

/// 中国地级行政区（含直辖市/港澳台）的行政区划代码与市中心坐标。
///
/// 数据来自阿里云 DataV 公开行政边界（仅取 adcode/名称/中心点），
/// 用于把 GPS 坐标或城市名解析成预警接口需要的城市级 adcode。
/// 中心点匹配为轻量近似：用于定位到地级市，不做边界判定。
class ChinaCityCode {
  final String adcode;
  final String name;
  final double lat;
  final double lon;

  const ChinaCityCode({
    required this.adcode,
    required this.name,
    required this.lat,
    required this.lon,
  });

  /// 去掉「市/自治州/地区/盟」等后缀的短名，如「深圳市」→「深圳」。
  String get shortName {
    var s = name;
    for (final suffix in const ['特别行政区','自治州','地区','盟','市']) {
      if (s.endsWith(suffix) && s.length > suffix.length + 1) {
        s = s.substring(0, s.length - suffix.length);
        break;
      }
    }
    return s;
  }
}

const List<ChinaCityCode> kChinaCityCodes = <ChinaCityCode>[
  ChinaCityCode(adcode: '110000', name: '北京市', lat: 39.904989, lon: 116.405285),
  ChinaCityCode(adcode: '120000', name: '天津市', lat: 39.125596, lon: 117.190182),
  ChinaCityCode(adcode: '130100', name: '石家庄市', lat: 38.045474, lon: 114.502461),
  ChinaCityCode(adcode: '130200', name: '唐山市', lat: 39.635113, lon: 118.175393),
  ChinaCityCode(adcode: '130300', name: '秦皇岛市', lat: 39.942531, lon: 119.586579),
  ChinaCityCode(adcode: '130400', name: '邯郸市', lat: 36.612273, lon: 114.490686),
  ChinaCityCode(adcode: '130500', name: '邢台市', lat: 37.068200, lon: 114.508851),
  ChinaCityCode(adcode: '130600', name: '保定市', lat: 38.867657, lon: 115.482331),
  ChinaCityCode(adcode: '130700', name: '张家口市', lat: 40.811901, lon: 114.884091),
  ChinaCityCode(adcode: '130800', name: '承德市', lat: 40.976204, lon: 117.939152),
  ChinaCityCode(adcode: '130900', name: '沧州市', lat: 38.310582, lon: 116.857461),
  ChinaCityCode(adcode: '131000', name: '廊坊市', lat: 39.523927, lon: 116.704441),
  ChinaCityCode(adcode: '131100', name: '衡水市', lat: 37.735097, lon: 115.665993),
  ChinaCityCode(adcode: '140100', name: '太原市', lat: 37.857014, lon: 112.549248),
  ChinaCityCode(adcode: '140200', name: '大同市', lat: 40.090310, lon: 113.295259),
  ChinaCityCode(adcode: '140300', name: '阳泉市', lat: 37.861188, lon: 113.583285),
  ChinaCityCode(adcode: '140400', name: '长治市', lat: 36.191112, lon: 113.113556),
  ChinaCityCode(adcode: '140500', name: '晋城市', lat: 35.497553, lon: 112.851274),
  ChinaCityCode(adcode: '140600', name: '朔州市', lat: 39.331261, lon: 112.433387),
  ChinaCityCode(adcode: '140700', name: '晋中市', lat: 37.696495, lon: 112.736465),
  ChinaCityCode(adcode: '140800', name: '运城市', lat: 35.022778, lon: 111.003957),
  ChinaCityCode(adcode: '140900', name: '忻州市', lat: 38.417690, lon: 112.733538),
  ChinaCityCode(adcode: '141000', name: '临汾市', lat: 36.084150, lon: 111.517973),
  ChinaCityCode(adcode: '141100', name: '吕梁市', lat: 37.524366, lon: 111.134335),
  ChinaCityCode(adcode: '150100', name: '呼和浩特市', lat: 40.818311, lon: 111.670801),
  ChinaCityCode(adcode: '150200', name: '包头市', lat: 40.658168, lon: 109.840405),
  ChinaCityCode(adcode: '150300', name: '乌海市', lat: 39.673734, lon: 106.825563),
  ChinaCityCode(adcode: '150400', name: '赤峰市', lat: 42.275317, lon: 118.956806),
  ChinaCityCode(adcode: '150500', name: '通辽市', lat: 43.617429, lon: 122.263119),
  ChinaCityCode(adcode: '150600', name: '鄂尔多斯市', lat: 39.817179, lon: 109.990290),
  ChinaCityCode(adcode: '150700', name: '呼伦贝尔市', lat: 49.215333, lon: 119.758168),
  ChinaCityCode(adcode: '150800', name: '巴彦淖尔市', lat: 40.757402, lon: 107.416959),
  ChinaCityCode(adcode: '150900', name: '乌兰察布市', lat: 41.034126, lon: 113.114543),
  ChinaCityCode(adcode: '152200', name: '兴安盟', lat: 46.076268, lon: 122.070317),
  ChinaCityCode(adcode: '152500', name: '锡林郭勒盟', lat: 43.944018, lon: 116.090996),
  ChinaCityCode(adcode: '152900', name: '阿拉善盟', lat: 38.844814, lon: 105.706422),
  ChinaCityCode(adcode: '210100', name: '沈阳市', lat: 41.796767, lon: 123.429096),
  ChinaCityCode(adcode: '210200', name: '大连市', lat: 38.914590, lon: 121.618622),
  ChinaCityCode(adcode: '210300', name: '鞍山市', lat: 41.110626, lon: 122.995632),
  ChinaCityCode(adcode: '210400', name: '抚顺市', lat: 41.875956, lon: 123.921109),
  ChinaCityCode(adcode: '210500', name: '本溪市', lat: 41.297909, lon: 123.770519),
  ChinaCityCode(adcode: '210600', name: '丹东市', lat: 40.124296, lon: 124.383044),
  ChinaCityCode(adcode: '210700', name: '锦州市', lat: 41.119269, lon: 121.135742),
  ChinaCityCode(adcode: '210800', name: '营口市', lat: 40.667432, lon: 122.235151),
  ChinaCityCode(adcode: '210900', name: '阜新市', lat: 42.011796, lon: 121.648962),
  ChinaCityCode(adcode: '211000', name: '辽阳市', lat: 41.269402, lon: 123.181520),
  ChinaCityCode(adcode: '211100', name: '盘锦市', lat: 41.124484, lon: 122.069570),
  ChinaCityCode(adcode: '211200', name: '铁岭市', lat: 42.290585, lon: 123.844279),
  ChinaCityCode(adcode: '211300', name: '朝阳市', lat: 41.576758, lon: 120.451176),
  ChinaCityCode(adcode: '211400', name: '葫芦岛市', lat: 40.755572, lon: 120.856394),
  ChinaCityCode(adcode: '220100', name: '长春市', lat: 43.886841, lon: 125.324500),
  ChinaCityCode(adcode: '220200', name: '吉林市', lat: 43.843577, lon: 126.553020),
  ChinaCityCode(adcode: '220300', name: '四平市', lat: 43.170344, lon: 124.370785),
  ChinaCityCode(adcode: '220400', name: '辽源市', lat: 42.902692, lon: 125.145349),
  ChinaCityCode(adcode: '220500', name: '通化市', lat: 41.721177, lon: 125.936501),
  ChinaCityCode(adcode: '220600', name: '白山市', lat: 41.942505, lon: 126.427839),
  ChinaCityCode(adcode: '220700', name: '松原市', lat: 45.118243, lon: 124.823608),
  ChinaCityCode(adcode: '220800', name: '白城市', lat: 45.619026, lon: 122.841114),
  ChinaCityCode(adcode: '222400', name: '延边朝鲜族自治州', lat: 42.904823, lon: 129.513228),
  ChinaCityCode(adcode: '230100', name: '哈尔滨市', lat: 45.756967, lon: 126.642464),
  ChinaCityCode(adcode: '230200', name: '齐齐哈尔市', lat: 47.342081, lon: 123.957920),
  ChinaCityCode(adcode: '230300', name: '鸡西市', lat: 45.300046, lon: 130.975966),
  ChinaCityCode(adcode: '230400', name: '鹤岗市', lat: 47.332085, lon: 130.277487),
  ChinaCityCode(adcode: '230500', name: '双鸭山市', lat: 46.643442, lon: 131.157304),
  ChinaCityCode(adcode: '230600', name: '大庆市', lat: 46.590734, lon: 125.112720),
  ChinaCityCode(adcode: '230700', name: '伊春市', lat: 47.724775, lon: 128.899396),
  ChinaCityCode(adcode: '230800', name: '佳木斯市', lat: 46.809606, lon: 130.361634),
  ChinaCityCode(adcode: '230900', name: '七台河市', lat: 45.771266, lon: 131.015584),
  ChinaCityCode(adcode: '231000', name: '牡丹江市', lat: 44.582962, lon: 129.618602),
  ChinaCityCode(adcode: '231100', name: '黑河市', lat: 50.249585, lon: 127.499023),
  ChinaCityCode(adcode: '231200', name: '绥化市', lat: 46.637393, lon: 126.992930),
  ChinaCityCode(adcode: '232700', name: '大兴安岭地区', lat: 52.335262, lon: 124.711526),
  ChinaCityCode(adcode: '310000', name: '上海市', lat: 31.231706, lon: 121.472644),
  ChinaCityCode(adcode: '320100', name: '南京市', lat: 32.041544, lon: 118.767413),
  ChinaCityCode(adcode: '320200', name: '无锡市', lat: 31.574729, lon: 120.301663),
  ChinaCityCode(adcode: '320300', name: '徐州市', lat: 34.261792, lon: 117.184811),
  ChinaCityCode(adcode: '320400', name: '常州市', lat: 31.772752, lon: 119.946973),
  ChinaCityCode(adcode: '320500', name: '苏州市', lat: 31.299379, lon: 120.619585),
  ChinaCityCode(adcode: '320600', name: '南通市', lat: 32.016212, lon: 120.864608),
  ChinaCityCode(adcode: '320700', name: '连云港市', lat: 34.600018, lon: 119.178821),
  ChinaCityCode(adcode: '320800', name: '淮安市', lat: 33.597506, lon: 119.021265),
  ChinaCityCode(adcode: '320900', name: '盐城市', lat: 33.377631, lon: 120.139998),
  ChinaCityCode(adcode: '321000', name: '扬州市', lat: 32.393159, lon: 119.421003),
  ChinaCityCode(adcode: '321100', name: '镇江市', lat: 32.204402, lon: 119.452753),
  ChinaCityCode(adcode: '321200', name: '泰州市', lat: 32.484882, lon: 119.915176),
  ChinaCityCode(adcode: '321300', name: '宿迁市', lat: 33.963008, lon: 118.275162),
  ChinaCityCode(adcode: '330100', name: '杭州市', lat: 30.287459, lon: 120.153576),
  ChinaCityCode(adcode: '330200', name: '宁波市', lat: 29.868388, lon: 121.549792),
  ChinaCityCode(adcode: '330300', name: '温州市', lat: 28.000575, lon: 120.672111),
  ChinaCityCode(adcode: '330400', name: '嘉兴市', lat: 30.762653, lon: 120.750865),
  ChinaCityCode(adcode: '330500', name: '湖州市', lat: 30.867198, lon: 120.102398),
  ChinaCityCode(adcode: '330600', name: '绍兴市', lat: 29.997117, lon: 120.582112),
  ChinaCityCode(adcode: '330700', name: '金华市', lat: 29.089524, lon: 119.649506),
  ChinaCityCode(adcode: '330800', name: '衢州市', lat: 28.941708, lon: 118.872630),
  ChinaCityCode(adcode: '330900', name: '舟山市', lat: 30.016028, lon: 122.106863),
  ChinaCityCode(adcode: '331000', name: '台州市', lat: 28.661378, lon: 121.428599),
  ChinaCityCode(adcode: '331100', name: '丽水市', lat: 28.451993, lon: 119.921786),
  ChinaCityCode(adcode: '340100', name: '合肥市', lat: 31.861190, lon: 117.283042),
  ChinaCityCode(adcode: '340200', name: '芜湖市', lat: 31.326319, lon: 118.376451),
  ChinaCityCode(adcode: '340300', name: '蚌埠市', lat: 32.939667, lon: 117.363228),
  ChinaCityCode(adcode: '340400', name: '淮南市', lat: 32.647574, lon: 117.018329),
  ChinaCityCode(adcode: '340500', name: '马鞍山市', lat: 31.689362, lon: 118.507906),
  ChinaCityCode(adcode: '340600', name: '淮北市', lat: 33.971707, lon: 116.794664),
  ChinaCityCode(adcode: '340700', name: '铜陵市', lat: 30.929935, lon: 117.816576),
  ChinaCityCode(adcode: '340800', name: '安庆市', lat: 30.508830, lon: 117.043551),
  ChinaCityCode(adcode: '341000', name: '黄山市', lat: 29.709239, lon: 118.317325),
  ChinaCityCode(adcode: '341100', name: '滁州市', lat: 32.303627, lon: 118.316264),
  ChinaCityCode(adcode: '341200', name: '阜阳市', lat: 32.896969, lon: 115.819729),
  ChinaCityCode(adcode: '341300', name: '宿州市', lat: 33.633891, lon: 116.984084),
  ChinaCityCode(adcode: '341500', name: '六安市', lat: 31.752889, lon: 116.507676),
  ChinaCityCode(adcode: '341600', name: '亳州市', lat: 33.869338, lon: 115.782939),
  ChinaCityCode(adcode: '341700', name: '池州市', lat: 30.656037, lon: 117.489157),
  ChinaCityCode(adcode: '341800', name: '宣城市', lat: 30.945667, lon: 118.757995),
  ChinaCityCode(adcode: '350100', name: '福州市', lat: 26.075302, lon: 119.306239),
  ChinaCityCode(adcode: '350200', name: '厦门市', lat: 24.490474, lon: 118.110220),
  ChinaCityCode(adcode: '350300', name: '莆田市', lat: 25.431011, lon: 119.007558),
  ChinaCityCode(adcode: '350400', name: '三明市', lat: 26.265444, lon: 117.635001),
  ChinaCityCode(adcode: '350500', name: '泉州市', lat: 24.908853, lon: 118.589421),
  ChinaCityCode(adcode: '350600', name: '漳州市', lat: 24.510897, lon: 117.661801),
  ChinaCityCode(adcode: '350700', name: '南平市', lat: 26.635627, lon: 118.178459),
  ChinaCityCode(adcode: '350800', name: '龙岩市', lat: 25.091603, lon: 117.029780),
  ChinaCityCode(adcode: '350900', name: '宁德市', lat: 26.659240, lon: 119.527082),
  ChinaCityCode(adcode: '360100', name: '南昌市', lat: 28.676493, lon: 115.892151),
  ChinaCityCode(adcode: '360200', name: '景德镇市', lat: 29.292560, lon: 117.214664),
  ChinaCityCode(adcode: '360300', name: '萍乡市', lat: 27.622946, lon: 113.852186),
  ChinaCityCode(adcode: '360400', name: '九江市', lat: 29.712034, lon: 115.992811),
  ChinaCityCode(adcode: '360500', name: '新余市', lat: 27.810834, lon: 114.930835),
  ChinaCityCode(adcode: '360600', name: '鹰潭市', lat: 28.238638, lon: 117.033838),
  ChinaCityCode(adcode: '360700', name: '赣州市', lat: 25.850970, lon: 114.940278),
  ChinaCityCode(adcode: '360800', name: '吉安市', lat: 27.111699, lon: 114.986373),
  ChinaCityCode(adcode: '360900', name: '宜春市', lat: 27.804300, lon: 114.391136),
  ChinaCityCode(adcode: '361000', name: '抚州市', lat: 27.983850, lon: 116.358351),
  ChinaCityCode(adcode: '361100', name: '上饶市', lat: 28.444420, lon: 117.971185),
  ChinaCityCode(adcode: '370100', name: '济南市', lat: 36.675807, lon: 117.000923),
  ChinaCityCode(adcode: '370200', name: '青岛市', lat: 36.082982, lon: 120.355173),
  ChinaCityCode(adcode: '370300', name: '淄博市', lat: 36.814939, lon: 118.047648),
  ChinaCityCode(adcode: '370400', name: '枣庄市', lat: 34.856424, lon: 117.557964),
  ChinaCityCode(adcode: '370500', name: '东营市', lat: 37.434564, lon: 118.664710),
  ChinaCityCode(adcode: '370600', name: '烟台市', lat: 37.539297, lon: 121.391382),
  ChinaCityCode(adcode: '370700', name: '潍坊市', lat: 36.709250, lon: 119.107078),
  ChinaCityCode(adcode: '370800', name: '济宁市', lat: 35.415393, lon: 116.587245),
  ChinaCityCode(adcode: '370900', name: '泰安市', lat: 36.194968, lon: 117.129063),
  ChinaCityCode(adcode: '371000', name: '威海市', lat: 37.509691, lon: 122.116394),
  ChinaCityCode(adcode: '371100', name: '日照市', lat: 35.428588, lon: 119.461208),
  ChinaCityCode(adcode: '371300', name: '临沂市', lat: 35.065282, lon: 118.326443),
  ChinaCityCode(adcode: '371400', name: '德州市', lat: 37.453968, lon: 116.307428),
  ChinaCityCode(adcode: '371500', name: '聊城市', lat: 36.456013, lon: 115.980367),
  ChinaCityCode(adcode: '371600', name: '滨州市', lat: 37.383542, lon: 118.016974),
  ChinaCityCode(adcode: '371700', name: '菏泽市', lat: 35.246531, lon: 115.469381),
  ChinaCityCode(adcode: '410100', name: '郑州市', lat: 34.757975, lon: 113.665412),
  ChinaCityCode(adcode: '410200', name: '开封市', lat: 34.797049, lon: 114.341447),
  ChinaCityCode(adcode: '410300', name: '洛阳市', lat: 34.663041, lon: 112.434468),
  ChinaCityCode(adcode: '410400', name: '平顶山市', lat: 33.735241, lon: 113.307718),
  ChinaCityCode(adcode: '410500', name: '安阳市', lat: 36.103442, lon: 114.352482),
  ChinaCityCode(adcode: '410600', name: '鹤壁市', lat: 35.748236, lon: 114.295444),
  ChinaCityCode(adcode: '410700', name: '新乡市', lat: 35.302616, lon: 113.883991),
  ChinaCityCode(adcode: '410800', name: '焦作市', lat: 35.239040, lon: 113.238266),
  ChinaCityCode(adcode: '410900', name: '濮阳市', lat: 35.768234, lon: 115.041299),
  ChinaCityCode(adcode: '411000', name: '许昌市', lat: 34.022956, lon: 113.826063),
  ChinaCityCode(adcode: '411100', name: '漯河市', lat: 33.575855, lon: 114.026405),
  ChinaCityCode(adcode: '411200', name: '三门峡市', lat: 34.777338, lon: 111.194099),
  ChinaCityCode(adcode: '411300', name: '南阳市', lat: 32.999082, lon: 112.540918),
  ChinaCityCode(adcode: '411400', name: '商丘市', lat: 34.437054, lon: 115.650497),
  ChinaCityCode(adcode: '411500', name: '信阳市', lat: 32.123274, lon: 114.075031),
  ChinaCityCode(adcode: '411600', name: '周口市', lat: 33.620357, lon: 114.649653),
  ChinaCityCode(adcode: '411700', name: '驻马店市', lat: 32.980169, lon: 114.024736),
  ChinaCityCode(adcode: '420100', name: '武汉市', lat: 30.584355, lon: 114.298572),
  ChinaCityCode(adcode: '420200', name: '黄石市', lat: 30.220074, lon: 115.077048),
  ChinaCityCode(adcode: '420300', name: '十堰市', lat: 32.646907, lon: 110.787916),
  ChinaCityCode(adcode: '420500', name: '宜昌市', lat: 30.702636, lon: 111.290843),
  ChinaCityCode(adcode: '420600', name: '襄阳市', lat: 32.042426, lon: 112.144146),
  ChinaCityCode(adcode: '420700', name: '鄂州市', lat: 30.396536, lon: 114.890593),
  ChinaCityCode(adcode: '420800', name: '荆门市', lat: 31.035420, lon: 112.204251),
  ChinaCityCode(adcode: '420900', name: '孝感市', lat: 30.926423, lon: 113.926655),
  ChinaCityCode(adcode: '421000', name: '荆州市', lat: 30.326857, lon: 112.238130),
  ChinaCityCode(adcode: '421100', name: '黄冈市', lat: 30.447711, lon: 114.879365),
  ChinaCityCode(adcode: '421200', name: '咸宁市', lat: 29.832798, lon: 114.328963),
  ChinaCityCode(adcode: '421300', name: '随州市', lat: 31.717497, lon: 113.373770),
  ChinaCityCode(adcode: '422800', name: '恩施土家族苗族自治州', lat: 30.283114, lon: 109.486990),
  ChinaCityCode(adcode: '430100', name: '长沙市', lat: 28.194090, lon: 112.982279),
  ChinaCityCode(adcode: '430200', name: '株洲市', lat: 27.835806, lon: 113.151737),
  ChinaCityCode(adcode: '430300', name: '湘潭市', lat: 27.829730, lon: 112.944052),
  ChinaCityCode(adcode: '430400', name: '衡阳市', lat: 26.900358, lon: 112.607693),
  ChinaCityCode(adcode: '430500', name: '邵阳市', lat: 27.237842, lon: 111.469230),
  ChinaCityCode(adcode: '430600', name: '岳阳市', lat: 29.370290, lon: 113.132855),
  ChinaCityCode(adcode: '430700', name: '常德市', lat: 29.040225, lon: 111.691347),
  ChinaCityCode(adcode: '430800', name: '张家界市', lat: 29.127401, lon: 110.479921),
  ChinaCityCode(adcode: '430900', name: '益阳市', lat: 28.570066, lon: 112.355042),
  ChinaCityCode(adcode: '431000', name: '郴州市', lat: 25.793589, lon: 113.032067),
  ChinaCityCode(adcode: '431100', name: '永州市', lat: 26.434516, lon: 111.608019),
  ChinaCityCode(adcode: '431200', name: '怀化市', lat: 27.550082, lon: 109.978240),
  ChinaCityCode(adcode: '431300', name: '娄底市', lat: 27.728136, lon: 112.008497),
  ChinaCityCode(adcode: '433100', name: '湘西土家族苗族自治州', lat: 28.314296, lon: 109.739735),
  ChinaCityCode(adcode: '440100', name: '广州市', lat: 23.125178, lon: 113.280637),
  ChinaCityCode(adcode: '440200', name: '韶关市', lat: 24.801322, lon: 113.591544),
  ChinaCityCode(adcode: '440300', name: '深圳市', lat: 22.547000, lon: 114.085947),
  ChinaCityCode(adcode: '440400', name: '珠海市', lat: 22.224979, lon: 113.553986),
  ChinaCityCode(adcode: '440500', name: '汕头市', lat: 23.371020, lon: 116.708463),
  ChinaCityCode(adcode: '440600', name: '佛山市', lat: 23.028762, lon: 113.122717),
  ChinaCityCode(adcode: '440700', name: '江门市', lat: 22.590431, lon: 113.094942),
  ChinaCityCode(adcode: '440800', name: '湛江市', lat: 21.274898, lon: 110.364977),
  ChinaCityCode(adcode: '440900', name: '茂名市', lat: 21.659751, lon: 110.919229),
  ChinaCityCode(adcode: '441200', name: '肇庆市', lat: 23.051546, lon: 112.472529),
  ChinaCityCode(adcode: '441300', name: '惠州市', lat: 23.079404, lon: 114.412599),
  ChinaCityCode(adcode: '441400', name: '梅州市', lat: 24.299112, lon: 116.117582),
  ChinaCityCode(adcode: '441500', name: '汕尾市', lat: 22.774485, lon: 115.364238),
  ChinaCityCode(adcode: '441600', name: '河源市', lat: 23.746266, lon: 114.697802),
  ChinaCityCode(adcode: '441700', name: '阳江市', lat: 21.859222, lon: 111.975107),
  ChinaCityCode(adcode: '441800', name: '清远市', lat: 23.685022, lon: 113.051227),
  ChinaCityCode(adcode: '441900', name: '东莞市', lat: 23.046237, lon: 113.746262),
  ChinaCityCode(adcode: '442000', name: '中山市', lat: 22.521113, lon: 113.382391),
  ChinaCityCode(adcode: '445100', name: '潮州市', lat: 23.661701, lon: 116.632301),
  ChinaCityCode(adcode: '445200', name: '揭阳市', lat: 23.543778, lon: 116.355733),
  ChinaCityCode(adcode: '445300', name: '云浮市', lat: 22.929801, lon: 112.044439),
  ChinaCityCode(adcode: '450100', name: '南宁市', lat: 22.824020, lon: 108.320004),
  ChinaCityCode(adcode: '450200', name: '柳州市', lat: 24.314617, lon: 109.411703),
  ChinaCityCode(adcode: '450300', name: '桂林市', lat: 25.274215, lon: 110.299121),
  ChinaCityCode(adcode: '450400', name: '梧州市', lat: 23.474803, lon: 111.297604),
  ChinaCityCode(adcode: '450500', name: '北海市', lat: 21.473343, lon: 109.119254),
  ChinaCityCode(adcode: '450600', name: '防城港市', lat: 21.614631, lon: 108.345478),
  ChinaCityCode(adcode: '450700', name: '钦州市', lat: 21.967127, lon: 108.624175),
  ChinaCityCode(adcode: '450800', name: '贵港市', lat: 23.093600, lon: 109.602146),
  ChinaCityCode(adcode: '450900', name: '玉林市', lat: 22.631360, lon: 110.154393),
  ChinaCityCode(adcode: '451000', name: '百色市', lat: 23.897742, lon: 106.616285),
  ChinaCityCode(adcode: '451100', name: '贺州市', lat: 24.414141, lon: 111.552056),
  ChinaCityCode(adcode: '451200', name: '河池市', lat: 24.695899, lon: 108.062105),
  ChinaCityCode(adcode: '451300', name: '来宾市', lat: 23.733766, lon: 109.229772),
  ChinaCityCode(adcode: '451400', name: '崇左市', lat: 22.404108, lon: 107.353926),
  ChinaCityCode(adcode: '460100', name: '海口市', lat: 20.031971, lon: 110.331190),
  ChinaCityCode(adcode: '460200', name: '三亚市', lat: 18.247872, lon: 109.508268),
  ChinaCityCode(adcode: '460300', name: '三沙市', lat: 16.831039, lon: 112.348820),
  ChinaCityCode(adcode: '460400', name: '儋州市', lat: 19.517486, lon: 109.576782),
  ChinaCityCode(adcode: '500000', name: '重庆市', lat: 29.533155, lon: 106.504962),
  ChinaCityCode(adcode: '510100', name: '成都市', lat: 30.659462, lon: 104.065735),
  ChinaCityCode(adcode: '510300', name: '自贡市', lat: 29.352765, lon: 104.773447),
  ChinaCityCode(adcode: '510400', name: '攀枝花市', lat: 26.580446, lon: 101.716007),
  ChinaCityCode(adcode: '510500', name: '泸州市', lat: 28.889138, lon: 105.443348),
  ChinaCityCode(adcode: '510600', name: '德阳市', lat: 31.127991, lon: 104.398651),
  ChinaCityCode(adcode: '510700', name: '绵阳市', lat: 31.464020, lon: 104.741722),
  ChinaCityCode(adcode: '510800', name: '广元市', lat: 32.433668, lon: 105.829757),
  ChinaCityCode(adcode: '510900', name: '遂宁市', lat: 30.513311, lon: 105.571331),
  ChinaCityCode(adcode: '511000', name: '内江市', lat: 29.587080, lon: 105.066138),
  ChinaCityCode(adcode: '511100', name: '乐山市', lat: 29.582024, lon: 103.761263),
  ChinaCityCode(adcode: '511300', name: '南充市', lat: 30.795281, lon: 106.082974),
  ChinaCityCode(adcode: '511400', name: '眉山市', lat: 30.048318, lon: 103.831788),
  ChinaCityCode(adcode: '511500', name: '宜宾市', lat: 28.760189, lon: 104.630825),
  ChinaCityCode(adcode: '511600', name: '广安市', lat: 30.456398, lon: 106.633369),
  ChinaCityCode(adcode: '511700', name: '达州市', lat: 31.209484, lon: 107.502262),
  ChinaCityCode(adcode: '511800', name: '雅安市', lat: 29.987722, lon: 103.001033),
  ChinaCityCode(adcode: '511900', name: '巴中市', lat: 31.858809, lon: 106.753669),
  ChinaCityCode(adcode: '512000', name: '资阳市', lat: 30.122211, lon: 104.641917),
  ChinaCityCode(adcode: '513200', name: '阿坝藏族羌族自治州', lat: 31.899792, lon: 102.221374),
  ChinaCityCode(adcode: '513300', name: '甘孜藏族自治州', lat: 30.050663, lon: 101.963815),
  ChinaCityCode(adcode: '513400', name: '凉山彝族自治州', lat: 27.886762, lon: 102.258746),
  ChinaCityCode(adcode: '520100', name: '贵阳市', lat: 26.578343, lon: 106.713478),
  ChinaCityCode(adcode: '520200', name: '六盘水市', lat: 26.584643, lon: 104.846743),
  ChinaCityCode(adcode: '520300', name: '遵义市', lat: 27.706626, lon: 106.937265),
  ChinaCityCode(adcode: '520400', name: '安顺市', lat: 26.245544, lon: 105.932188),
  ChinaCityCode(adcode: '520500', name: '毕节市', lat: 27.301693, lon: 105.285010),
  ChinaCityCode(adcode: '520600', name: '铜仁市', lat: 27.718346, lon: 109.191555),
  ChinaCityCode(adcode: '522300', name: '黔西南布依族苗族自治州', lat: 25.088120, lon: 104.897971),
  ChinaCityCode(adcode: '522600', name: '黔东南苗族侗族自治州', lat: 26.583352, lon: 107.977488),
  ChinaCityCode(adcode: '522700', name: '黔南布依族苗族自治州', lat: 26.258219, lon: 107.517156),
  ChinaCityCode(adcode: '530100', name: '昆明市', lat: 25.040609, lon: 102.712251),
  ChinaCityCode(adcode: '530300', name: '曲靖市', lat: 25.501557, lon: 103.797851),
  ChinaCityCode(adcode: '530400', name: '玉溪市', lat: 24.350461, lon: 102.543907),
  ChinaCityCode(adcode: '530500', name: '保山市', lat: 25.111802, lon: 99.167133),
  ChinaCityCode(adcode: '530600', name: '昭通市', lat: 27.336999, lon: 103.717216),
  ChinaCityCode(adcode: '530700', name: '丽江市', lat: 26.872108, lon: 100.233026),
  ChinaCityCode(adcode: '530800', name: '普洱市', lat: 22.777321, lon: 100.972344),
  ChinaCityCode(adcode: '530900', name: '临沧市', lat: 23.886567, lon: 100.086970),
  ChinaCityCode(adcode: '532300', name: '楚雄彝族自治州', lat: 25.041988, lon: 101.546046),
  ChinaCityCode(adcode: '532500', name: '红河哈尼族彝族自治州', lat: 23.366775, lon: 103.384182),
  ChinaCityCode(adcode: '532600', name: '文山壮族苗族自治州', lat: 23.369510, lon: 104.244010),
  ChinaCityCode(adcode: '532800', name: '西双版纳傣族自治州', lat: 22.001724, lon: 100.797941),
  ChinaCityCode(adcode: '532900', name: '大理白族自治州', lat: 25.589449, lon: 100.225668),
  ChinaCityCode(adcode: '533100', name: '德宏傣族景颇族自治州', lat: 24.436694, lon: 98.578363),
  ChinaCityCode(adcode: '533300', name: '怒江傈僳族自治州', lat: 25.850949, lon: 98.854304),
  ChinaCityCode(adcode: '533400', name: '迪庆藏族自治州', lat: 27.826853, lon: 99.706463),
  ChinaCityCode(adcode: '540100', name: '拉萨市', lat: 29.660361, lon: 91.132212),
  ChinaCityCode(adcode: '540200', name: '日喀则市', lat: 29.267519, lon: 88.885148),
  ChinaCityCode(adcode: '540300', name: '昌都市', lat: 31.136875, lon: 97.178452),
  ChinaCityCode(adcode: '540400', name: '林芝市', lat: 29.654693, lon: 94.362348),
  ChinaCityCode(adcode: '540500', name: '山南市', lat: 29.236023, lon: 91.766529),
  ChinaCityCode(adcode: '540600', name: '那曲市', lat: 31.476004, lon: 92.060214),
  ChinaCityCode(adcode: '542500', name: '阿里地区', lat: 32.503187, lon: 80.105498),
  ChinaCityCode(adcode: '610100', name: '西安市', lat: 34.263161, lon: 108.948024),
  ChinaCityCode(adcode: '610200', name: '铜川市', lat: 34.916582, lon: 108.979608),
  ChinaCityCode(adcode: '610300', name: '宝鸡市', lat: 34.369315, lon: 107.144870),
  ChinaCityCode(adcode: '610400', name: '咸阳市', lat: 34.333439, lon: 108.705117),
  ChinaCityCode(adcode: '610500', name: '渭南市', lat: 34.499381, lon: 109.502882),
  ChinaCityCode(adcode: '610600', name: '延安市', lat: 36.596537, lon: 109.490810),
  ChinaCityCode(adcode: '610700', name: '汉中市', lat: 33.077668, lon: 107.028621),
  ChinaCityCode(adcode: '610800', name: '榆林市', lat: 38.290162, lon: 109.741193),
  ChinaCityCode(adcode: '610900', name: '安康市', lat: 32.690300, lon: 109.029273),
  ChinaCityCode(adcode: '611000', name: '商洛市', lat: 33.868319, lon: 109.939776),
  ChinaCityCode(adcode: '620100', name: '兰州市', lat: 36.058039, lon: 103.823557),
  ChinaCityCode(adcode: '620200', name: '嘉峪关市', lat: 39.786529, lon: 98.277304),
  ChinaCityCode(adcode: '620300', name: '金昌市', lat: 38.514238, lon: 102.187888),
  ChinaCityCode(adcode: '620400', name: '白银市', lat: 36.545680, lon: 104.173606),
  ChinaCityCode(adcode: '620500', name: '天水市', lat: 34.578529, lon: 105.724998),
  ChinaCityCode(adcode: '620600', name: '武威市', lat: 37.929996, lon: 102.634697),
  ChinaCityCode(adcode: '620700', name: '张掖市', lat: 38.932897, lon: 100.455472),
  ChinaCityCode(adcode: '620800', name: '平凉市', lat: 35.542790, lon: 106.684691),
  ChinaCityCode(adcode: '620900', name: '酒泉市', lat: 39.744023, lon: 98.510795),
  ChinaCityCode(adcode: '621000', name: '庆阳市', lat: 35.734218, lon: 107.638372),
  ChinaCityCode(adcode: '621100', name: '定西市', lat: 35.579578, lon: 104.626294),
  ChinaCityCode(adcode: '621200', name: '陇南市', lat: 33.388598, lon: 104.929379),
  ChinaCityCode(adcode: '622900', name: '临夏回族自治州', lat: 35.599446, lon: 103.212006),
  ChinaCityCode(adcode: '623000', name: '甘南藏族自治州', lat: 34.986354, lon: 102.911008),
  ChinaCityCode(adcode: '630100', name: '西宁市', lat: 36.623178, lon: 101.778916),
  ChinaCityCode(adcode: '630200', name: '海东市', lat: 36.502916, lon: 102.103270),
  ChinaCityCode(adcode: '632200', name: '海北藏族自治州', lat: 36.959435, lon: 100.901059),
  ChinaCityCode(adcode: '632300', name: '黄南藏族自治州', lat: 35.517744, lon: 102.019988),
  ChinaCityCode(adcode: '632500', name: '海南藏族自治州', lat: 36.280353, lon: 100.619542),
  ChinaCityCode(adcode: '632600', name: '果洛藏族自治州', lat: 34.473600, lon: 100.242143),
  ChinaCityCode(adcode: '632700', name: '玉树藏族自治州', lat: 33.004049, lon: 97.008522),
  ChinaCityCode(adcode: '632800', name: '海西蒙古族藏族自治州', lat: 37.374663, lon: 97.370785),
  ChinaCityCode(adcode: '640100', name: '银川市', lat: 38.466370, lon: 106.278179),
  ChinaCityCode(adcode: '640200', name: '石嘴山市', lat: 39.013330, lon: 106.376173),
  ChinaCityCode(adcode: '640300', name: '吴忠市', lat: 37.986165, lon: 106.199409),
  ChinaCityCode(adcode: '640400', name: '固原市', lat: 36.004561, lon: 106.285241),
  ChinaCityCode(adcode: '640500', name: '中卫市', lat: 37.514951, lon: 105.189568),
  ChinaCityCode(adcode: '650100', name: '乌鲁木齐市', lat: 43.792818, lon: 87.617733),
  ChinaCityCode(adcode: '650200', name: '克拉玛依市', lat: 45.595886, lon: 84.873946),
  ChinaCityCode(adcode: '650400', name: '吐鲁番市', lat: 42.947613, lon: 89.184078),
  ChinaCityCode(adcode: '650500', name: '哈密市', lat: 42.833248, lon: 93.513160),
  ChinaCityCode(adcode: '652300', name: '昌吉回族自治州', lat: 44.014577, lon: 87.304012),
  ChinaCityCode(adcode: '652700', name: '博尔塔拉蒙古自治州', lat: 44.903258, lon: 82.074778),
  ChinaCityCode(adcode: '652800', name: '巴音郭楞蒙古自治州', lat: 41.768552, lon: 86.150969),
  ChinaCityCode(adcode: '652900', name: '阿克苏地区', lat: 41.170712, lon: 80.265068),
  ChinaCityCode(adcode: '653000', name: '克孜勒苏柯尔克孜自治州', lat: 39.713431, lon: 76.172825),
  ChinaCityCode(adcode: '653100', name: '喀什地区', lat: 39.467664, lon: 75.989138),
  ChinaCityCode(adcode: '653200', name: '和田地区', lat: 37.110687, lon: 79.925330),
  ChinaCityCode(adcode: '654000', name: '伊犁哈萨克自治州', lat: 43.921860, lon: 81.317946),
  ChinaCityCode(adcode: '654200', name: '塔城地区', lat: 46.746301, lon: 82.985732),
  ChinaCityCode(adcode: '654300', name: '阿勒泰地区', lat: 47.848393, lon: 88.139630),
  ChinaCityCode(adcode: '710000', name: '台湾省', lat: 25.044332, lon: 121.509062),
  ChinaCityCode(adcode: '810000', name: '香港特别行政区', lat: 22.320048, lon: 114.173355),
  ChinaCityCode(adcode: '820000', name: '澳门特别行政区', lat: 22.198951, lon: 113.549090),
];

/// 城市名 / 坐标 → 城市级 adcode 解析。
class ChinaCityResolver {
  const ChinaCityResolver._();

  static double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
  }

  /// 按名称匹配：全称/短名精确优先，其次包含匹配；多个命中且给了坐标时取最近。
  static ChinaCityCode? byName(String? raw, {double? lat, double? lon}) {
    final q = (raw ?? '').trim();
    if (q.isEmpty) return null;
    ChinaCityCode? exact;
    final partial = <ChinaCityCode>[];
    for (final c in kChinaCityCodes) {
      final short = c.shortName;
      if (q == c.name || q == short) {
        exact = c;
        break;
      }
      if (q.contains(short) || short.contains(q) || q.contains(c.name)) {
        partial.add(c);
      }
    }
    if (exact != null) return exact;
    if (partial.isEmpty) return null;
    if (lat == null || lon == null) return partial.first;
    partial.sort((a, b) =>
        _distanceKm(lat, lon, a.lat, a.lon).compareTo(_distanceKm(lat, lon, b.lat, b.lon)));
    return partial.first;
  }

  /// 最近的地级市中心；超过 [maxDistanceKm] 视为不在国内城市密集区，返回 null。
  static ChinaCityCode? nearest(double lat, double lon, {double maxDistanceKm = 90}) {
    ChinaCityCode? best;
    var bestD = maxDistanceKm;
    for (final c in kChinaCityCodes) {
      final d = _distanceKm(lat, lon, c.lat, c.lon);
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return best;
  }

  /// 综合解析：有城市名先按名称；名称未命中或为空时按坐标就近。
  /// 坐标为 (0,0) 等无效值时不做就近匹配。
  static ChinaCityCode? resolve({String? city, double? lat, double? lon}) {
    final named = byName(city, lat: lat, lon: lon);
    if (named != null) return named;
    if (lat == null || lon == null) return null;
    if (lat.abs() < 0.01 && lon.abs() < 0.01) return null;
    if (lat < 3 || lat > 54 || lon < 73 || lon > 136) return null;
    return nearest(lat, lon);
  }
}
