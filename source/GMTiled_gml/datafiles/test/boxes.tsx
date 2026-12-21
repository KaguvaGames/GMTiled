<?xml version="1.0" encoding="UTF-8"?>
<tileset version="1.10" tiledversion="1.12.2" name="boxes" class="Set" tilewidth="24" tileheight="24" spacing="3" margin="2" tilecount="24" columns="6">
 <properties><property name="author" value="me &amp; nobody else"/></properties>
 <image source="boxes.png" width="163" height="109"/>
 <tile id="1" type="Wall"><properties><property name="solid" type="bool" value="true"/><property name="strength" type="int" value="5"/></properties></tile>
 <tile id="2" type="Slope"><objectgroup draworder="index" id="2"><object id="1" x="0" y="24"><polygon points="0,0 24,-24 24,0"/></object></objectgroup></tile>
 <tile id="3"><objectgroup draworder="index" id="2"><object id="1" x="4" y="4" width="16" height="16"><ellipse/></object><object id="2" x="2" y="20" width="20" height="4"/></objectgroup></tile>
 <tile id="4"><properties><property name="solid" type="bool" value="true"/><property name="one_way" type="bool" value="true"/></properties></tile>
 <tile id="5"><objectgroup draworder="index" id="2"><object id="1" x="0" y="0"><polygon points="0,0 24,0 24,8 8,8 8,24 0,24"/></object></objectgroup></tile>
 <tile id="6"><animation><frame tileid="6" duration="100"/><frame tileid="7" duration="250"/><frame tileid="8" duration="50"/></animation></tile>
 <tile id="12"><animation><frame tileid="12" duration="90"/><frame tileid="13" duration="90"/></animation></tile>
</tileset>
