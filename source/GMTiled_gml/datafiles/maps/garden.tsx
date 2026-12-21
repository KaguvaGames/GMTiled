<?xml version="1.0" encoding="UTF-8"?>
<tileset version="1.10" tiledversion="1.12.2" name="garden" tilewidth="64" tileheight="64" tilecount="10" columns="5">
 <grid orientation="isometric" width="64" height="32"/>
 <image source="garden.png" width="320" height="128"/>
 <tile id="4" type="Water"><properties><property name="solid" type="bool" value="true"/></properties><animation><frame tileid="4" duration="350"/><frame tileid="5" duration="350"/><frame tileid="6" duration="350"/></animation></tile>
 <tile id="7"><properties><property name="solid" type="bool" value="true"/></properties></tile>
 <tile id="8"><properties><property name="solid" type="bool" value="true"/></properties></tile>
 <tile id="9"><objectgroup draworder="index" id="2"><object id="1" x="24" y="44" width="16" height="9"><ellipse/></object></objectgroup></tile>
</tileset>
