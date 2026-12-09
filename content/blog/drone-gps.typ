#import "@tola/source:0.0.0": tola-meta
#import "/site/components.typ": img-box, side-by-side, table-wrap, video-box

#tola-meta((
  title: "A Guide on how NOT to solder a GPS to a drone",
  published: datetime(year: 2026, month: 12, day: 7),
))

Earlier this year I bought myself a BetaFPV Pavo 20 Pro II after seeing a lot of FPV drone videos on social media and immediately becoming fascinated by the though of flying around in real life. However, this drone has in my opinion one major flaw: It's missing a on board GPS, so you don't know how fast you're actually flying which can be a problem in certain areas. Additionally, should you ever crash in tall grass or a wheat field with the battery getting yanked out good luck finding the tiny drone. So I decided for myself that I want to mod a small GPS onto the drone.

= Selecting the parts

#img-box(
  "/static/web-assets/images/gps-module.jpg",
  width: 240,
  float: "right",
  alt: "FlyFishRC M10 Mini GPS with soldered cables",
  caption: "FlyFishRC M10 Mini GPS",
) <gps-module>

I went with a FlyFishRC M10 Mini GPS from AliExpress since it was fairly cheap (12€) and a lot of people online tend to recommend it. Also, the listing I bought came with a small mount so I did not have to 3D print anything.

As you can see in @gps-module my soldering skills aren't the best. I think I used way too much flux but in the end the measured resistance on the module using a voltmeter was fine.

= Soldering attempt \#1


#side-by-side(
  right-width: 225,
  [
    #lorem(200)
  ],
  [
    #img-box(
      "/static/web-assets/images/pretinned.jpg",
      width: 240,
      caption: "Pretinned pads on the FC",
    ) <pretinned>
    #html.div(style: "height: 1.8rem")[]
    #img-box(
      "/static/web-assets/images/first-solder.jpg",
      width: 240,
      caption: "First soldering attempt",
    ) <first-solder>
  ],
)

#video-box(
  "https://media.plamper.org/DJI_0017_vp9.webm",
  poster: "https://media.plamper.org/DJI_0017_poster.webp",
  caption: [A quick flight test with the new GPS, I censored the top left coordinates to not dox myself (excuse my bad flying skills)],
)

