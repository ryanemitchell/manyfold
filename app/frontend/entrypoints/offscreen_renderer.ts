import * as Comlink from 'comlink'
import '~/javascript/src/comlink_event_handler'

import * as THREE from 'three'
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js'
import { STLLoader } from 'three/addons/loaders/STLLoader.js'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { DRACOLoader } from 'three/addons/loaders/DRACOLoader.js'
import { ThreeMFLoader } from 'threejs-webworker-3mf-loader'
import { PLYLoader } from 'three/addons/loaders/PLYLoader.js'
import { TDSLoader } from 'three/addons/loaders/TDSLoader.js'
import { FBXLoader } from 'three/addons/loaders/FBXLoader.js'
import { GCodeLoader } from 'three/addons/loaders/GCodeLoader.js'
import { LDrawLoader } from 'three/addons/loaders/LDrawLoader.js'
import { Rhino3dmLoader } from 'three/addons/loaders/3DMLoader.js'

import { OrbitControls } from '../javascript/src/orbit_controls.js'
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js'
import { SSAOPass } from 'three/addons/postprocessing/SSAOPass.js'
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js'
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js'
import { CanvasProxy } from '../javascript/src/canvas_proxy'
import { LDrawConditionalLineMaterial } from 'three/addons/materials/LDrawConditionalLineMaterial.js'

const loaders = {
  '3mf': ThreeMFLoader,
  drc: DRACOLoader,
  gltf: GLTFLoader,
  glb: GLTFLoader,
  obj: OBJLoader,
  stl: STLLoader,
  ply: PLYLoader,
  '3ds': TDSLoader,
  fbx: FBXLoader,
  gcode: GCodeLoader,
  ldr: LDrawLoader,
  mpd: LDrawLoader,
  '3dm': Rhino3dmLoader
}

export class OffscreenRenderer {
  canvas: CanvasProxy
  renderer: THREE.WebGLRenderer
  settings: DOMStringMap
  scene: THREE.Scene
  composer: EffectComposer
  camera: THREE.PerspectiveCamera
  controls: OrbitControls
  gridHelper: THREE.GridHelper
  bedGrid: THREE.GridHelper | null = null
  cameraOffsetBeforeBed: THREE.Vector3 | null = null
  ready: boolean = false

  cbLoadComplete: any = null
  cbLoadProgress: any = null
  cbLoadError: any = null

  constructor (
    canvas: HTMLCanvasElement,
    settings: DOMStringMap
  ) {
    this.canvas = new CanvasProxy(canvas)
    this.renderer = new THREE.WebGLRenderer({ canvas: this.canvas.realCanvas })
    this.settings = settings
    this.setup()
  }

  handleEvent (event): void {
    this.canvas.handleEvent(event)
  }

  setup (): void {
    this.scene = new THREE.Scene()
    this.scene.background = new THREE.Color(this.settings.backgroundColour ?? '#000000')
    this.camera = new THREE.PerspectiveCamera(
      50,
      this.canvas.clientWidth / this.canvas.clientHeight,
      0.1,
      100000
    )
    this.controls = new OrbitControls(this.camera, this.canvas as any)
    this.controls.enableDamping = true
    this.controls.enablePan = this.controls.enableZoom = (this.settings.enablePanZoom === 'true')
    this.controls.keyPanSpeed = 35
    this.controls.keyRotateFactor = 10
    this.controls.listenToKeyEvents(this.canvas as unknown as HTMLElement)
    // Add lighting
    const gridSizeX = parseInt(this.settings.gridSizeX ?? '10', 10)
    const gridSizeZ = parseInt(this.settings.gridSizeZ ?? '10', 10)
    this.scene.add(new THREE.HemisphereLight(0xffffff, 0xcccccc))
    const light = new THREE.DirectionalLight()
    light.position.set(gridSizeX, 50, gridSizeZ)
    this.scene.add(light)
    const light2 = new THREE.DirectionalLight()
    light2.position.set(-gridSizeX, 50, gridSizeZ)
    this.scene.add(light2)
    // Set up render passes
    this.composer = new EffectComposer(this.renderer)
    this.composer.addPass(new RenderPass(this.scene, this.camera))
    if (this.settings.renderStyle === 'shadowed') {
      const ssaoPass = new SSAOPass(this.scene, this.camera)
      ssaoPass.output = SSAOPass.OUTPUT.Default
      ssaoPass.minDistance = 0
      ssaoPass.maxDistance = 50
      this.composer.addPass(ssaoPass)
    }
    this.composer.addPass(new OutputPass())
  }

  async load (cbLoadComplete, cbLoadProgress, cbLoadError): Promise<void> {
    // Store callbacks
    this.cbLoadComplete = cbLoadComplete
    this.cbLoadProgress = cbLoadProgress
    this.cbLoadError = cbLoadError
    // Load
    const LoaderClass: THREE.Loader | null = loaders[this.settings.format as string]
    if (LoaderClass !== null) {
      // Create loader
      // @ts-expect-error
      const loader = new LoaderClass()
      // Set up DRACO loader for GLTF
      if (loader instanceof GLTFLoader) {
        const dracoLoader = new DRACOLoader()
        dracoLoader.setDecoderPath('https://www.gstatic.com/draco/versioned/decoders/1.5.7/')
        loader.setDRACOLoader(dracoLoader)
      } else if (loader instanceof DRACOLoader) {
        loader.setDecoderPath('https://www.gstatic.com/draco/versioned/decoders/1.5.7/')
      } else if (loader instanceof LDrawLoader) {
        loader.setConditionalLineMaterial(LDrawConditionalLineMaterial)
        loader.setPartsLibraryPath('https://raw.githubusercontent.com/gkjohnson/ldraw-parts-library/master/complete/ldraw/')
        await loader.preloadMaterials('https://raw.githubusercontent.com/gkjohnson/ldraw-parts-library/master/complete/ldraw/LDConfig.ldr')
      } else if (loader instanceof Rhino3dmLoader) {
        loader.setLibraryPath('https://cdn.jsdelivr.net/npm/rhino3dm@8.17.0/')
      }
      // Load
      loader.load(
        this.settings.previewUrl ?? '',
        this.onLoad.bind(this),
        this.onLoadProgress.bind(this),
        this.onLoadError.bind(this)
      )
    }
  }

  onLoadProgress (xhr): void {
    const percentage = Math.floor((xhr.loaded / xhr.total) * 100)
    this.cbLoadProgress(percentage)
  }

  onLoad (model): void {
    let material: THREE.Material = new THREE.MeshLambertMaterial({
      flatShading: true,
      color: (this.settings.objectColour ?? '#cccccc')
    })

    switch (this.settings.renderStyle) {
      case 'normals':
        material = new THREE.MeshNormalMaterial({
          flatShading: true
        })
        break
    }
    // find mesh
    let object: THREE.Mesh | THREE.Group | null = null
    if (model.type === 'BufferGeometry') {
      object = new THREE.Mesh(model, material)
    } else if ('scene' in model) {
      object = model.scene
    } else {
      object = model
    }
    // Set material
    if (object == null) { return }
    const overwriteMaterials = this.settings.renderStyle !== 'original'
    object.traverse(function (node: THREE.Mesh) {
      if (node.isMesh) {
        if (node.material == null || overwriteMaterials) {
          node.material = material
        }
      }
    })
    // Transform coordinate system and rescale for LDraw
    if (this.settings.format === 'ldr' || this.settings.format === 'mpd') {
      const coordSystemTransform = new THREE.Matrix4()
      coordSystemTransform.set(
        0.4,
        0,
        0,
        0, // x -> x
        0,
        -0.4,
        0,
        0, // y -> -y
        0,
        0,
        -0.4,
        0, // z -> -z
        0,
        0,
        0,
        1
      )
      object.applyMatrix4(coordSystemTransform)
    }
    // Transform to screen coords from print
    if (this.settings.yUp !== 'true') {
      const coordSystemTransform = new THREE.Matrix4()
      coordSystemTransform.set(
        1,
        0,
        0,
        0, // x -> x
        0,
        0,
        1,
        0, // z -> y
        0,
        -1,
        0,
        0, // y -> -z
        0,
        0,
        0,
        1
      )
      object.applyMatrix4(coordSystemTransform)
    }
    // Calculate bounding volumes
    const bbox = new THREE.Box3().setFromObject(object)
    const centre = new THREE.Vector3()
    bbox.getCenter(centre)
    const bsphere = new THREE.Sphere()
    bbox.getBoundingSphere(bsphere)
    const modelHeight = bbox.max.y - bbox.min.y
    // Centre the model
    object.position.set(-centre.x, -bbox.min.y, -centre.z)

    // Configure camera
    this.camera.position.z = this.camera.position.y = this.camera.position.x = bsphere.radius * 1.6
    this.controls.target.set(0, modelHeight / 2, 0)
    this.scene.add(object)
    // Add the grid
    if (this.settings.showGrid === 'true') {
      const gridSizeX = parseInt(this.settings.gridSizeX ?? '10', 10)
      // TODO: use grid size Z here, see #834
      this.gridHelper = new THREE.GridHelper(
        gridSizeX,
        gridSizeX / 10,
        'magenta',
        'cyan'
      )
      this.scene.add(this.gridHelper)
    }

    // Let's go!
    this.ready = true
    this.render()

    // Listen for control updates and re-render
    this.controls.addEventListener('change', this.render.bind(this))

    // Report load complete
    this.cbLoadComplete()
  }

  // Print-bed grid, sized in mm (model files are in mm and the scene is not
  // rescaled except for LDraw). The model already sits on y=0.
  setBedGrid (visible: boolean, sizeMm: number): void {
    if (this.bedGrid !== null) {
      this.scene.remove(this.bedGrid)
      this.bedGrid.dispose()
      this.bedGrid = null
    }
    if (visible && sizeMm > 0) {
      let divisions = Math.round(sizeMm / 10)
      if (sizeMm % 10 !== 0 && sizeMm % 16 === 0) { divisions = sizeMm / 16 }
      this.bedGrid = new THREE.GridHelper(sizeMm, divisions, 0xff8800, 0x888888)
      this.bedGrid.position.y = -0.05 // avoid z-fighting with the settings grid
      this.scene.add(this.bedGrid)
      this.fitCameraToBed(sizeMm)
    } else if (this.cameraOffsetBeforeBed !== null) {
      this.camera.position.copy(this.controls.target).add(this.cameraOffsetBeforeBed)
      this.cameraOffsetBeforeBed = null
    }
    this.controls.update()
    this.render()
  }

  // Pull the camera back far enough to see the whole bed; remember where it
  // was so hiding the bed restores the original framing.
  fitCameraToBed (sizeMm: number): void {
    const offset = this.camera.position.clone().sub(this.controls.target)
    if (this.cameraOffsetBeforeBed === null) {
      this.cameraOffsetBeforeBed = offset.clone()
    }
    const needed = sizeMm * 1.3
    if (offset.length() < needed) {
      offset.setLength(needed)
      this.camera.position.copy(this.controls.target).add(offset)
    }
  }

  // Slow turntable using OrbitControls' built-in auto-rotate. The render loop
  // keeps itself going via the controls' change events while rotating.
  setAutoRotate (enabled: boolean): void {
    this.controls.autoRotate = enabled
    this.controls.autoRotateSpeed = 1.0 // ~60s per orbit
    this.render()
  }

  onLoadError (e): void {
    console.log(e)
    this.cbLoadError()
  }

  onResize (width, height, pixelRatio): void {
    this.canvas.resize(width, height)
    this.renderer.setSize(width, height, false)
    this.composer.setSize(width, height)
    // Update camera
    this.camera.aspect = width / height
    this.camera.updateProjectionMatrix()
    // Update pixel ratio
    this.renderer.setPixelRatio(pixelRatio)
    this.composer.setPixelRatio(pixelRatio)
    // Render!
    this.render()
  }

  render (): void {
    setTimeout(() => {
      requestAnimationFrame(this.onAnimationFrame.bind(this))
    }, 16) // ms per 60fps frame, near enough
  }

  onAnimationFrame (): void {
    if (!this.ready || this.canvas === null || this.renderer === null) {
      return
    }
    // Update controls to allow animation of damping
    this.controls.update()
    // Render
    this.composer.render()
  }

  cleanup (): void {
    if (typeof this.scene !== 'undefined' && this.scene !== null) {
      this.scene.traverse(function (node) {
        if (node instanceof THREE.Mesh) {
          node.geometry.dispose()
          node.material.dispose()
        }
      })
    }
  }
}

Comlink.expose(OffscreenRenderer)
