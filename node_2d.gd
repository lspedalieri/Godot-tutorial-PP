extends Node2D

# Larghezza della finestra di rendering in pixel
const SCREEN_WIDTH: float = 1152.0
# Altezza della finestra di rendering in pixel
const SCREEN_HEIGHT: float = 648.0
# Larghezza fisica della pista in unità mondo
const ROAD_WIDTH: float = 3.0
# Lunghezza del singolo segmento sull'asse Z in unità mondo
const SEGMENT_LENGTH: float = 2.0
# Altezza della telecamera virtuale rispetto all'asse Y
const CAMERA_HEIGHT: float = 1.5
# Numero di segmenti processati in avanti per il rendering
const DRAW_DISTANCE: int = 300

# Posizione corrente del giocatore sull'asse Z (profondità)
var player_z: float = 0.0
# Posizione corrente del giocatore sull'asse X (orizzontale)
var player_x: float = 0.0
# Velocità corrente sull'asse Z
var speed: float = 0.0
# Limite massimo di velocità
const MAX_SPEED: float = 150.0

# Classe contenitore per i dati del singolo segmento di pista
class Segment:
	# Coordinata Z iniziale del segmento nel mondo 3D
	var world_z1: float
	# Coordinata Z finale del segmento nel mondo 3D
	var world_z2: float
	# Valore di curvatura applicato (+ destra, - sinistra)
	var curve: float

	# Coordinata X proiettata a schermo (inizio segmento)
	var screen_x1: float
	# Coordinata Y proiettata a schermo (inizio segmento)
	var screen_y1: float
	# Larghezza proiettata a schermo (inizio segmento)
	var screen_w1: float
	# Coordinata X proiettata a schermo (fine segmento)
	var screen_x2: float
	# Coordinata Y proiettata a schermo (fine segmento)
	var screen_y2: float
	# Larghezza proiettata a schermo (fine segmento)
	var screen_w2: float
   
	# Riferimento in memoria alla texture dello sprite (null se vuoto)
	var sprite_texture: Texture2D = null
	# Moltiplicatore di posizionamento X (-1 = bordo sinistro, 0 = centro, 1 = bordo destro)
	var sprite_x: float = 0.0
	
# Array contenente la totalità dei segmenti della pista
var segments: Array[Segment] = []

# Funzione di inizializzazione nativa di Godot
func _ready() -> void:
	# Genera i dati strutturali della pista in memoria
	_build_road()

# Metodo per la costruzione della struttura dati della pista
func _build_road() -> void:
	# Ciclo di generazione per 2000 segmenti totali
	for i in range(300):
		# Istanziazione di un nuovo segmento
		var seg = Segment.new()
		# Calcolo Z iniziale basato sull'indice e la costante
		seg.world_z1 = i * SEGMENT_LENGTH
		# Calcolo Z finale basato sull'indice successivo e la costante
		seg.world_z2 = (i + 1) * SEGMENT_LENGTH

		# Inserimento di curve vettoriali di test tramite range di indici
		if i > 50 and i < 200:
			# Assegnazione di una curva positiva verso destra
			seg.curve = 0.02
		# Condizione logica per curva a sinistra
		elif i > 300 and i < 500:
			# Assegnazione di una curva negativa verso sinistra
			seg.curve = -0.02
		# Default fallback per i restanti segmenti
		else:
			# Assegnazione valore neutrale di rettilineo
			seg.curve = 0.0
		# Inserimento del segmento nell'array globale
		segments.append(seg)

# Ciclo logico nativo di Godot engine
func _process(delta: float) -> void:
	# Acquisizione input nativo per accelerazione
	if Input.is_action_pressed("ui_up"):
		# Interpolazione velocità verso il limite massimo prestabilito
		speed = move_toward(speed, MAX_SPEED, 80.0 * delta)
	# Acquisizione input nativo per frenata controllata
	elif Input.is_action_pressed("ui_down"):
		# Interpolazione rapida della velocità verso zero
		speed = move_toward(speed, 0.0, 120.0 * delta)
	# Condizione di inerzia priva di input diretto
	else:
		# Decelerazione passiva progressiva
		speed = move_toward(speed, 0.0, 30.0 * delta)

	# Acquisizione input per trazione a sinistra
	if Input.is_action_pressed("ui_left"):
		# Modifica lineare della posizione X a sinistra
		player_x -= 3.0 * delta
	# Acquisizione input per trazione a destra
	elif Input.is_action_pressed("ui_right"):
		# Modifica lineare della posizione X a destra
		player_x += 3.0 * delta

	# Progressione su Z rispetto alla velocità normalizzata dal framerate
	player_z += speed * delta
	# Estrapolazione dinamica della lunghezza totale della geometria
	var track_length = segments.size() * SEGMENT_LENGTH
	# Operazione di modulo iterativo per l'asse Z
	while player_z >= track_length:
		# Detrazione per chiusura infinita del loop
		player_z -= track_length

	# Chiamata asincrona al rendering stack engine
	queue_redraw()

# Override del processo di rendering grafico
func _draw() -> void:
	# Generazione background del box celeste (Cielo)
	draw_rect(Rect2(0, 0, SCREEN_WIDTH, SCREEN_HEIGHT / 2), Color("4ab4ff"))
	# Generazione background del box verde (Terreno)
	draw_rect(Rect2(0, SCREEN_HEIGHT / 2, SCREEN_WIDTH, SCREEN_HEIGHT / 2), Color("006400"))

	# Caching puntatore dimensione totale array
	var total_segments = segments.size()
	# Identificazione indice start tramite divisione Z
	var start_index = int(player_z / SEGMENT_LENGTH) % total_segments

	# Accumulatore geometrico per angolo d'inclinazione
	var dx: float = 0.0
	# Accumulatore orizzontale derivato
	var x_offset: float = 0.0

	# CICLO 1: Proiezione vettoriale e stoccaggio (dalla telecamera all'orizzonte)
	for n in range(DRAW_DISTANCE):
		# Calcolo posizione circolare nell'array
		var seg_index = (start_index + n) % total_segments
		# Accesso al blocco memoria segmento
		var seg = segments[seg_index]

		# Offset variabile per compensare sfasamenti al reset dell'array
		var z_offset = 0.0
		# Controllo se il segmento ricade dopo il cap dell'array (effetto wrap)
		if seg_index < start_index:
			# Shift fittizio del segmento tramite addizione lunghezza pista
			z_offset = total_segments * SEGMENT_LENGTH

		# Localizzazione Z punto iniziale normalizzata sul giocatore
		var rel_z1 = (seg.world_z1 + z_offset) - player_z
		# Localizzazione Z punto finale normalizzata sul giocatore
		var rel_z2 = (seg.world_z2 + z_offset) - player_z

		# Clamp al near-clipping plane per impedire divisioni per zero
		if rel_z1 <= 0.1:
			# Overwrite della variabile limitrofa
			rel_z1 = 0.1

		# Addizione della convergenza locale segmento
		dx += seg.curve
		# Incremento offset totale con nuova convergenza
		x_offset += dx

		# Processamento trasformazione coordinate 3D -> 2D 
		_project(seg, rel_z1, rel_z2, x_offset)

	# CICLO 2: Routine Rasterizzazione Painter's Algorithm (dall'orizzonte alla telecamera)
	for n in range(DRAW_DISTANCE - 1, -1, -1):
		# Medesimo calcolo circolare su index pre-elaborato
		var seg_index = (start_index + n) % total_segments
		# Acquisizione cache proiettata
		var seg = segments[seg_index]

		# Evita errori di calcolo se Y top eccede Y bottom (backface clipping limit)
		if seg.screen_y1 <= seg.screen_y2:
			# Jump iterazione se invalido
			continue

		# Validazione modulo 3 logico per colorazione sfalsata
		var is_alternate = (seg_index / 3) % 2 == 0
		# Setup HEX erba condizionato
		var grass_color = Color("107c10") if is_alternate else Color("006400")
		# Setup HEX asfalto condizionato
		var road_color = Color("404040") if is_alternate else Color("484848")
		# Setup HEX cordolo condizionato
		var rumble_color = Color("e00000") if is_alternate else Color("ffffff")

		# Disegno blocco erba prospettico per il segmento specifico
		draw_rect(Rect2(0, seg.screen_y2, SCREEN_WIDTH, seg.screen_y1 - seg.screen_y2), grass_color)

		# Disegno trapezio strato primario (Cordolo largo 1.1x)
		_draw_trapezoid(seg.screen_x1, seg.screen_y1, seg.screen_w1 * 1.1, seg.screen_x2, seg.screen_y2, seg.screen_w2 * 1.1, rumble_color)

		# Disegno trapezio strato secondario (Asfalto standard 1.0x) sovrascrivente il centro
		_draw_trapezoid(seg.screen_x1, seg.screen_y1, seg.screen_w1, seg.screen_x2, seg.screen_y2, seg.screen_w2, road_color)
		
		# Calcolo dinamico del fattore di scala per il billboard associato al segmento
		var sprite_scale_factor = 1.0 / rel_z1
		
		# Chiamata alla routine di rendering dello sprite sul livello Z corrente
		_render_sprite(seg, sprite_scale_factor)

# Motore matematico della proiezione focale pseudo-3D
func _project(seg: Segment, rel_z1: float, rel_z2: float, x_offset: float) -> void:
	# Calcolo legge dell'inverso al quadrato punto base
	var scale1 = 1.0 / rel_z1
	# Calcolo legge dell'inverso al quadrato punto vertice
	var scale2 = 1.0 / rel_z2

	# Fissaggio centro del piano di rendering (asse X)
	var cx = SCREEN_WIDTH / 2.0
	# Fissaggio centro del piano di rendering (asse Y)
	var cy = SCREEN_HEIGHT / 2.0

	# Shift logico del viewpoint punto 1 compensato dalla camera (player_x)
	var vx1 = x_offset - player_x
	# Shift logico del viewpoint punto 2 con bias di inclinazione segmento
	var vx2 = (x_offset + seg.curve) - player_x

	# Mapping X proiettato sul quadrante screen per origine segmento
	seg.screen_x1 = cx + (scale1 * vx1 * cx)
	# Mapping Y proiettato sul quadrante basato sull'asse Y virtuale
	seg.screen_y1 = cy + (scale1 * CAMERA_HEIGHT * cy)
	# Calcolo proporzionale dello spessore (w1)
	seg.screen_w1 = scale1 * ROAD_WIDTH * cx

	# Mapping X proiettato sul quadrante screen per vertice segmento
	seg.screen_x2 = cx + (scale2 * vx2 * cx)
	# Mapping Y proiettato sul quadrante screen per vertice segmento
	seg.screen_y2 = cy + (scale2 * CAMERA_HEIGHT * cy)
	# Calcolo proporzionale dello spessore al vertice (w2)
	seg.screen_w2 = scale2 * ROAD_WIDTH * cx

# Funzione bridge per API OpenGL primitiva `draw_polygon`
func _draw_trapezoid(x1: float, y1: float, w1: float, x2: float, y2: float, w2: float, color: Color) -> void:
	# Costruzione array clock-wise di vertici Packed per Godot core
	var pts = PackedVector2Array([
		# Costante base Left
		Vector2(x1 - w1, y1),
		# Costante Top-Left
		Vector2(x2 - w2, y2),
		# Costante Top-Right
		Vector2(x2 + w2, y2),
		# Costante base Right
		Vector2(x1 + w1, y1)
	])
	# Esecuzione chiamata raw su buffer frame
	draw_polygon(pts, PackedColorArray([color]))
	
	
# Metodo per il calcolo dei vertici del billboard 2D
func _render_sprite(seg: Segment, scale_factor: float) -> void:
	# Uscita prematura dalla funzione se il segmento non contiene un asset grafico
	if seg.sprite_texture == null:
		# Interruzione dell'esecuzione del blocco
		return
		
	# Acquisizione della larghezza originale dell'asset in pixel
	var tex_w = seg.sprite_texture.get_width()
	# Acquisizione dell'altezza originale dell'asset in pixel
	var tex_h = seg.sprite_texture.get_height()
	
	# Moltiplicatore globale per la dimensione dello sprite rispetto al mondo
	var sprite_scale_multiplier = 2.5
	
	# Calcolo della larghezza dello sprite proiettata a schermo
	var dest_w = tex_w * scale_factor * sprite_scale_multiplier
	# Calcolo dell'altezza dello sprite proiettata a schermo
	var dest_h = tex_h * scale_factor * sprite_scale_multiplier
	
	# Calcolo dell'origine X ancorata al centro del segmento e spostata in base a sprite_x
	var dest_x = seg.screen_x1 + (seg.screen_w1 * seg.sprite_x) - (dest_w * 0.5)
	# Calcolo dell'origine Y spostata verso l'alto (sottrazione) per poggiare sulla carreggiata
	var dest_y = seg.screen_y1 - dest_h
	
	# Validazione di visibilità: rendering solo se parzialmente visibile sull'asse X
	if dest_x + dest_w > 0 and dest_x < SCREEN_WIDTH:
		# Generazione della bounding box finale in spazio schermo
		var rect = Rect2(dest_x, dest_y, dest_w, dest_h)
		# Chiamata all'API nativa per il rendering diretto della risorsa
		draw_texture_rect(seg.sprite_texture, rect, false)
