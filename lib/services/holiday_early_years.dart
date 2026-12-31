part of 'holiday_calendar.dart';

// 国务院办公厅各年度通知。日期含相连的周末，跨年元旦按 1 月 1 日所在年份归档。
const _earlySchedules = <int, List<_Break>>{
  // https://www.ndrc.gov.cn/xwdt/xwfb/200712/t20071218_957836.html
  2008: [
    _Break(StatutoryHoliday.newYear, 20071230, 20080101, [20071229]),
    _Break(StatutoryHoliday.springFestival, 20080206, 20080212, [
      20080202,
      20080203,
    ]),
    _Break(StatutoryHoliday.qingming, 20080404, 20080406),
    _Break(StatutoryHoliday.labourDay, 20080501, 20080503, [20080504]),
    _Break(StatutoryHoliday.dragonBoat, 20080607, 20080609),
    _Break(StatutoryHoliday.midAutumn, 20080913, 20080915),
    _Break(StatutoryHoliday.nationalDay, 20080929, 20081005, [
      20080927,
      20080928,
    ]),
  ],
  // https://weinan.qinfeng.gov.cn/info/1109/50251.htm
  2009: [
    _Break(StatutoryHoliday.newYear, 20090101, 20090103, [20090104]),
    _Break(StatutoryHoliday.springFestival, 20090125, 20090131, [
      20090124,
      20090201,
    ]),
    _Break(StatutoryHoliday.qingming, 20090404, 20090406),
    _Break(StatutoryHoliday.labourDay, 20090501, 20090503),
    _Break(StatutoryHoliday.dragonBoat, 20090528, 20090530, [20090531]),
    _Break.combined(20091001, 20091008, [20090927, 20091010]),
  ],
  // https://xxgk.jl.gov.cn/szf/gkml/201812/t20181205_5349989.html
  2010: [
    _Break(StatutoryHoliday.newYear, 20100101, 20100103),
    _Break(StatutoryHoliday.springFestival, 20100213, 20100219, [
      20100220,
      20100221,
    ]),
    _Break(StatutoryHoliday.qingming, 20100403, 20100405),
    _Break(StatutoryHoliday.labourDay, 20100501, 20100503),
    _Break(StatutoryHoliday.dragonBoat, 20100614, 20100616, [
      20100612,
      20100613,
    ]),
    _Break(StatutoryHoliday.midAutumn, 20100922, 20100924, [
      20100919,
      20100925,
    ]),
    _Break(StatutoryHoliday.nationalDay, 20101001, 20101007, [
      20100926,
      20101009,
    ]),
  ],
  // https://www.sport.gov.cn/bgt/n4961/c644158/content.html
  2011: [
    _Break(StatutoryHoliday.newYear, 20110101, 20110103),
    _Break(StatutoryHoliday.springFestival, 20110202, 20110208, [
      20110130,
      20110212,
    ]),
    _Break(StatutoryHoliday.qingming, 20110403, 20110405, [20110402]),
    _Break(StatutoryHoliday.labourDay, 20110430, 20110502),
    _Break(StatutoryHoliday.dragonBoat, 20110604, 20110606),
    _Break(StatutoryHoliday.midAutumn, 20110910, 20110912),
    _Break(StatutoryHoliday.nationalDay, 20111001, 20111007, [
      20111008,
      20111009,
    ]),
  ],
  // https://www.sz.gov.cn/zfgb/2012_1/gb770/content/post_5002918.html
  2012: [
    _Break(StatutoryHoliday.newYear, 20120101, 20120103, [20111231]),
    _Break(StatutoryHoliday.springFestival, 20120122, 20120128, [
      20120121,
      20120129,
    ]),
    _Break(StatutoryHoliday.qingming, 20120402, 20120404, [20120331, 20120401]),
    _Break(StatutoryHoliday.labourDay, 20120429, 20120501, [20120428]),
    _Break(StatutoryHoliday.dragonBoat, 20120622, 20120624),
    _Break.combined(20120930, 20121007, [20120929]),
  ],
  // https://www.sport.gov.cn/bgt/n4962/c649722/content.html
  2013: [
    _Break(StatutoryHoliday.newYear, 20130101, 20130103, [20130105, 20130106]),
    _Break(StatutoryHoliday.springFestival, 20130209, 20130215, [
      20130216,
      20130217,
    ]),
    _Break(StatutoryHoliday.qingming, 20130404, 20130406, [20130407]),
    _Break(StatutoryHoliday.labourDay, 20130429, 20130501, [
      20130427,
      20130428,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20130610, 20130612, [
      20130608,
      20130609,
    ]),
    _Break(StatutoryHoliday.midAutumn, 20130919, 20130921, [20130922]),
    _Break(StatutoryHoliday.nationalDay, 20131001, 20131007, [
      20130929,
      20131012,
    ]),
  ],
  // https://wlt.xizang.gov.cn/xwzx_69/tzgg/201404/t20140414_117470.html
  2014: [
    _Break(StatutoryHoliday.newYear, 20140101, 20140101),
    _Break(StatutoryHoliday.springFestival, 20140131, 20140206, [
      20140126,
      20140208,
    ]),
    _Break(StatutoryHoliday.qingming, 20140405, 20140407),
    _Break(StatutoryHoliday.labourDay, 20140501, 20140503, [20140504]),
    _Break(StatutoryHoliday.dragonBoat, 20140531, 20140602),
    _Break(StatutoryHoliday.midAutumn, 20140906, 20140908),
    _Break(StatutoryHoliday.nationalDay, 20141001, 20141007, [
      20140928,
      20141011,
    ]),
  ],
  // https://www.nea.gov.cn/2015-01/08/c_133904166.htm
  // 中秋补休并入国庆 https://www.hongshan.gov.cn/zfbm/qswj/fdzdgknr/tzgg/201509/t20150921_250430.shtml
  2015: [
    _Break(StatutoryHoliday.newYear, 20150101, 20150103, [20150104]),
    _Break(StatutoryHoliday.springFestival, 20150218, 20150224, [
      20150215,
      20150228,
    ]),
    _Break(StatutoryHoliday.qingming, 20150404, 20150406),
    _Break(StatutoryHoliday.labourDay, 20150501, 20150503),
    _Break(StatutoryHoliday.dragonBoat, 20150620, 20150622),
    _Break(StatutoryHoliday.midAutumn, 20150926, 20150927),
    _Break(StatutoryHoliday.nationalDay, 20151001, 20151007, [20151010]),
  ],
  // https://www.nea.gov.cn/2015-12/11/c_134905936.htm
  2016: [
    _Break(StatutoryHoliday.newYear, 20160101, 20160103),
    _Break(StatutoryHoliday.springFestival, 20160207, 20160213, [
      20160206,
      20160214,
    ]),
    _Break(StatutoryHoliday.qingming, 20160402, 20160404),
    _Break(StatutoryHoliday.labourDay, 20160430, 20160502),
    _Break(StatutoryHoliday.dragonBoat, 20160609, 20160611, [20160612]),
    _Break(StatutoryHoliday.midAutumn, 20160915, 20160917, [20160918]),
    _Break(StatutoryHoliday.nationalDay, 20161001, 20161007, [
      20161008,
      20161009,
    ]),
  ],
  // https://www.nea.gov.cn/2016-12/07/c_135887860.htm
  2017: [
    _Break(StatutoryHoliday.newYear, 20161231, 20170102),
    _Break(StatutoryHoliday.springFestival, 20170127, 20170202, [
      20170122,
      20170204,
    ]),
    _Break(StatutoryHoliday.qingming, 20170402, 20170404, [20170401]),
    _Break(StatutoryHoliday.labourDay, 20170429, 20170501),
    _Break(StatutoryHoliday.dragonBoat, 20170528, 20170530, [20170527]),
    _Break.combined(20171001, 20171008, [20170930]),
  ],
};
