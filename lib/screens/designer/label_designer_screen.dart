import 'dart:math';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum ElementType { text, qr, barcode, logo }

class LabelElement {
  String id;
  ElementType type;
  double x;
  double y;
  double width;
  double height;
  String content;
  int fontSize;
  bool isSelected;

  LabelElement({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.content,
    this.fontSize = 14,
    this.width = 80,
    this.height = 40,
    this.isSelected = false,
  });

  LabelElement copyWith({
    String? id,
    ElementType? type,
    double? x,
    double? y,
    double? width,
    double? height,
    String? content,
    int? fontSize,
    bool? isSelected,
  }) {
    return LabelElement(
      id: id ?? this.id,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      content: content ?? this.content,
      fontSize: fontSize ?? this.fontSize,
      isSelected: isSelected ?? this.isSelected,
    );
  }
}

class LabelDesignerScreen extends StatefulWidget {
  final String designId;
  final double width;
  final double height;

  const LabelDesignerScreen({
    super.key,
    required this.designId,
    required this.width,
    required this.height,
  });

  @override
  State<LabelDesignerScreen> createState() => _LabelDesignerScreenState();
}

class _LabelDesignerScreenState extends State<LabelDesignerScreen> {
  final List<LabelElement> _elements = [];
  bool _isLoading = true;
  String? _companyLogoUrl;
  LabelElement? _selectedElement;
  double _scale = 1.0;
  TransformationController _transformationController =
      TransformationController();
  final GlobalKey _interactiveViewerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadCompanyLogo();
    _loadElements();
  }

  // ================= LOAD COMPANY LOGO =================
  Future<void> _loadCompanyLogo() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final response = await Supabase.instance.client
          .from('companies')
          .select('logo_url')
          .eq('user_id', userId)
          .single();

      if (mounted) {
        setState(() {
          _companyLogoUrl = response['logo_url'];
        });
      }
    } catch (e) {
      print('Error loading company logo: $e');
    }
  }

  // ================= LOAD ELEMENTS =================
  Future<void> _loadElements() async {
    try {
      final data = await Supabase.instance.client
          .from('receipt_elements')
          .select()
          .eq('design_id', widget.designId);

      _elements.clear();

      for (final e in data) {
        _elements.add(
          LabelElement(
            id: e['id'],
            type: ElementType.values.firstWhere((t) => t.name == e['type']),
            x: (e['x'] as num).toDouble(),
            y: (e['y'] as num).toDouble(),
            content: e['content'],
            fontSize: e['font_size'] ?? 14,
            width: (e['width'] ?? 80).toDouble(),
            height: (e['height'] ?? 40).toDouble(),
          ),
        );
      }

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print('Error loading elements: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ================= SAVE DESIGN =================
  Future<void> _saveDesign() async {
    try {
      await Supabase.instance.client
          .from('receipt_elements')
          .delete()
          .eq('design_id', widget.designId);

      final List<Map<String, dynamic>> elementsData = _elements.map((e) {
        return {
          'design_id': widget.designId,
          'type': e.type.name,
          'x': e.x,
          'y': e.y,
          'content': e.content,
          'font_size': e.fontSize,
          'width': e.width,
          'height': e.height,
        };
      }).toList();

      await Supabase.instance.client
          .from('receipt_elements')
          .insert(elementsData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Design saved successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving design: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ================= ADD ELEMENTS =================
  void _addText() {
    final element = _newElement(
      ElementType.text,
      'Order #123',
      w: 120,
      h: 40,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  void _addQR() {
    final element = _newElement(
      ElementType.qr,
      'ORDER-${Random().nextInt(10000)}',
      w: 100,
      h: 100,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  void _addBarcode() {
    final element = _newElement(
      ElementType.barcode,
      'ORDER${Random().nextInt(10000)}',
      w: 150,
      h: 60,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  void _addLogo() {
    if (_companyLogoUrl == null || _companyLogoUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No company logo available. Please upload one first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final element = _newElement(
      ElementType.logo,
      _companyLogoUrl!,
      w: 100,
      h: 100,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  void _addWeightText() {
    final element = _newElement(
      ElementType.text,
      'Weight: {{weight}}kg',
      w: 120,
      h: 40,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  void _addDynamicDate() {
    final element = _newElement(
      ElementType.text,
      'Printed on: {{date}}',
      w: 180,
      h: 40,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  void _addPrice() {
    final element = _newElement(
      ElementType.text,
      'Total: ₹{{amount}}',
      w: 140,
      h: 40,
    );
    _deselectAll();
    _elements.add(element);
    _selectElement(element);
  }

  LabelElement _newElement(ElementType type, String content,
      {double w = 80, double h = 40}) {
    return LabelElement(
      id: Random().nextInt(999999).toString(),
      type: type,
      x: 20, // Always start at visible area
      y: 20,
      content: content,
      fontSize: 16,
      width: w,
      height: h,
    );
  }

  // ================= ELEMENT SELECTION =================
  void _selectElement(LabelElement element) {
    setState(() {
      _deselectAll();
      element.isSelected = true;
      _selectedElement = element;
    });
  }

  void _deselectAll() {
    for (var element in _elements) {
      element.isSelected = false;
    }
    _selectedElement = null;
  }

  void _deleteSelected() {
    if (_selectedElement != null) {
      setState(() {
        _elements.removeWhere((e) => e.id == _selectedElement!.id);
        _selectedElement = null;
      });
    }
  }

  // ================= TEXT EDIT =================
  void _editText(LabelElement e) {
    final textController = TextEditingController(text: e.content);
    final fontSizeController = TextEditingController(text: e.fontSize.toString());

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Text'),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textController,
                decoration: const InputDecoration(
                  labelText: 'Text Content',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Font Size:'),
                  Expanded(
                    child: Slider(
                      min: 8,
                      max: 72,
                      value: e.fontSize.toDouble(),
                      onChanged: (value) {
                        setState(() {
                          e.fontSize = value.toInt();
                          fontSizeController.text = value.toInt().toString();
                        });
                      },
                    ),
                  ),
                  SizedBox(
                    width: 50,
                    child: TextField(
                      controller: fontSizeController,
                      keyboardType: TextInputType.number,
                      onChanged: (value) {
                        final size = int.tryParse(value) ?? e.fontSize;
                        if (size >= 8 && size <= 72) {
                          setState(() => e.fontSize = size);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => e.content = textController.text);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ================= RESIZE ELEMENT =================
  void _resizeElement(LabelElement e) {
    double newWidth = e.width;
    double newHeight = e.height;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('Resize Element'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text('Width:'),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Slider(
                        min: 30,
                        max: 300,
                        value: newWidth,
                        onChanged: (value) {
                          setState(() => newWidth = value);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      child: Text(
                        newWidth.toStringAsFixed(0),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Text('Height:'),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Slider(
                        min: 30,
                        max: 300,
                        value: newHeight,
                        onChanged: (value) {
                          setState(() => newHeight = value);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      child: Text(
                        newHeight.toStringAsFixed(0),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    e.width = newWidth;
                    e.height = newHeight;
                  });
                  Navigator.pop(context);
                },
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ================= DYNAMIC TEXT RESOLUTION =================
  String _resolveDynamicText(String text, {String weight = "2", String amount = "1500"}) {
    final now = DateTime.now();
    final date =
        "${now.day} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][now.month - 1]} ${now.year}";
    return text
        .replaceAll('{{date}}', date)
        .replaceAll('{{weight}}', weight)
        .replaceAll('{{amount}}', amount);
  }

  // ================= SHOW PREVIEW =================
  void _showPreview() {
    final dynamicData = {
      'orderNumber': '#ORD${Random().nextInt(10000)}',
      'weight': '2',
      'amount': '1500',
      'date': DateTime.now(),
      'customerName': 'John Doe',
      'address': '123 Main St, City',
      'phone': '+91 9876543210',
    };

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PrintPreviewScreen(
          elements: _elements,
          width: widget.width,
          height: widget.height,
          dynamicData: dynamicData,
        ),
      ),
    );
  }

  // ================= BUILD ELEMENT WIDGET =================
  Widget _buildElement(LabelElement e) {
    final isSelected = e.isSelected;
    
    return Positioned(
      left: e.x,
      top: e.y,
      child: GestureDetector(
        onTap: () => _selectElement(e),
        onPanUpdate: (details) {
          if (!isSelected) return;
          
          setState(() {
            e.x = (e.x + details.delta.dx / _scale).clamp(0, widget.width - e.width);
            e.y = (e.y + details.delta.dy / _scale).clamp(0, widget.height - e.height);
          });
        },
        child: Container(
          width: e.width,
          height: e.height,
          decoration: BoxDecoration(
            border: Border.all(
              color: isSelected ? Colors.blue : Colors.blue.withOpacity(0.3),
              width: isSelected ? 2 : 1,
            ),
            color: isSelected ? Colors.blue.withOpacity(0.05) : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Stack(
            children: [
              // Content
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: _buildElementContent(e),
                ),
              ),
              
              // Resize handle (only for selected)
              if (isSelected) ...[
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onPanUpdate: (details) {
                      setState(() {
                        e.width = (e.width + details.delta.dx / _scale).clamp(30, widget.width - e.x);
                        e.height = (e.height + details.delta.dy / _scale).clamp(30, widget.height - e.y);
                      });
                    },
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildElementContent(LabelElement e) {
    switch (e.type) {
      case ElementType.text:
        return SingleChildScrollView(
          child: Text(
            _resolveDynamicText(e.content),
            style: TextStyle(
              fontSize: e.fontSize.toDouble(),
              color: Colors.black,
            ),
            textAlign: TextAlign.center,
            maxLines: null,
          ),
        );
      case ElementType.qr:
        return QrImageView(
          data: e.content,
          version: QrVersions.auto,
          size: e.width,
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        );
      case ElementType.barcode:
        return BarcodeWidget(
          barcode: Barcode.code128(),
          data: e.content,
          width: e.width,
          height: e.height,
          color: Colors.black,
        );
      case ElementType.logo:
        return _companyLogoUrl != null
            ? Image.network(
                _companyLogoUrl!,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                          : null,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[200],
                    child: Center(
                      child: Icon(Icons.image_not_supported,
                          color: Colors.grey),
                    ),
                  );
                },
              )
            : Container(
                color: Colors.grey[200],
                child: Center(
                  child: Icon(Icons.business, color: Colors.grey),
                ),
              );
    }
  }

  // ================= BUILD UI =================
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;

    return Scaffold(
      appBar: AppBar(
        title: Text('Perfect Labeler - Design Studio', style: TextStyle(fontWeight: FontWeight.bold,color: Colors.white),),
       flexibleSpace: Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          Theme.of(context).colorScheme.primary,
          Theme.of(context).colorScheme.primary.withOpacity(0.9),
        ],
      ),
    ),
  ),

        actions: [
          IconButton(
            icon: Icon(Icons.preview,color: Colors.white,),
            tooltip: 'Preview',
            onPressed: _showPreview,
          ),
          if (!isSmallScreen) ...[
            IconButton(
              icon: Icon(Icons.text_fields,),
              tooltip: 'Add Text',
              onPressed: _addText,
            ),
            IconButton(
              icon: Icon(Icons.qr_code,),
              tooltip: 'Add QR Code',
              onPressed: _addQR,
            ),
            IconButton(
              icon: Icon(Icons.line_weight,),
              tooltip: 'Add Barcode',
              onPressed: _addBarcode,
            ),
            IconButton(
              icon: Icon(Icons.image,),
              tooltip: 'Add Company Logo',
              onPressed: _addLogo,
            ),
            IconButton(
              icon: Icon(Icons.monetization_on,),
              tooltip: 'Add Price',
              onPressed: _addPrice,
            ),
            IconButton(
              icon: Icon(Icons.save,),
              tooltip: 'Save Design',
              onPressed: _saveDesign,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          // Toolbar for small screens
          if (isSmallScreen)
            Container(
              padding: EdgeInsets.symmetric(vertical: 8),
              color: Colors.grey[100],
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildToolbarButton(Icons.text_fields, 'Text', _addText),
                    _buildToolbarButton(Icons.qr_code, 'QR', _addQR),
                    _buildToolbarButton(Icons.line_weight, 'Barcode', _addBarcode),
                    _buildToolbarButton(Icons.image, 'Logo', _addLogo),
                    _buildToolbarButton(Icons.monetization_on, 'Price', _addPrice),
                    _buildToolbarButton(Icons.preview, 'Preview', _showPreview),
                    _buildToolbarButton(Icons.save, 'Save', _saveDesign),
                  ],
                ),
              ),
            ),

          // Selected element controls
          if (_selectedElement != null)
            Container(
              padding: EdgeInsets.all(8),
              color: Colors.blue[50],
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Selected: ${_selectedElement!.type.name.toUpperCase()}',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      if (_selectedElement!.type == ElementType.text)
                        ElevatedButton.icon(
                          icon: Icon(Icons.edit, size: 18),
                          label: Text('Edit'),
                          onPressed: () => _editText(_selectedElement!),
                          style: ElevatedButton.styleFrom(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                        ),
                      SizedBox(width: 8),
                      ElevatedButton.icon(
                        icon: Icon(Icons.aspect_ratio, size: 18),
                        label: Text('Resize'),
                        onPressed: () => _resizeElement(_selectedElement!),
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                      SizedBox(width: 8),
                      IconButton(
                        icon: Icon(Icons.delete, color: Colors.red),
                        onPressed: _deleteSelected,
                        tooltip: 'Delete Element',
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Design canvas
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: InteractiveViewer(
                  key: _interactiveViewerKey,
                  minScale: 0.1,
                  maxScale: 5.0,
                  boundaryMargin: EdgeInsets.all(double.infinity),
                  constrained: false,
                  transformationController: _transformationController,
                  onInteractionUpdate: (details) {
                    if (details.scale != null) {
                      _scale = details.scale!;
                    }
                  },
                  child: Container(
                    width: widget.width,
                    height: widget.height,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.blue[900]!, width: 3),
                    ),
                    child: Stack(
                      children: [
                        // Grid background
                        CustomPaint(
                          size: Size(widget.width, widget.height),
                          painter: GridPainter(),
                        ),
                        
                        // Label elements
                        ..._elements.map(_buildElement).toList(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Footer info
          Container(
            padding: EdgeInsets.all(8),
            color: Colors.grey[100],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Label Size: ${widget.width}mm × ${widget.height}mm',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      'Canvas Size: ${widget.width.toInt()}px × ${widget.height.toInt()}px',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
                Text(
                  'Elements: ${_elements.length}',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                if (_companyLogoUrl != null)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.green),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Logo Available',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.green[700],
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'center_fab',
            mini: true,
            onPressed: () {
              _transformationController.value = Matrix4.identity()
                ..translate(screenSize.width / 2 - widget.width / 2, 
                            screenSize.height / 2 - widget.height / 2);
            },
            child: Icon(Icons.center_focus_strong,),
            tooltip: 'Center View',
          ),
          SizedBox(height: 8),
          FloatingActionButton(
            heroTag: 'zoom_out_fab',
            mini: true,
            onPressed: () {
              _transformationController.value =
                  Matrix4.identity().scaled(_scale * 0.8);
              setState(() {
                _scale *= 0.8;
              });
            },
            child: Icon(Icons.zoom_out),
            tooltip: 'Zoom Out',
          ),
          SizedBox(height: 8),
          FloatingActionButton(
            heroTag: 'zoom_in_fab',
            mini: true,
            onPressed: () {
              _transformationController.value =
                  Matrix4.identity().scaled(_scale * 1.2);
              setState(() {
                _scale *= 1.2;
              });
            },
            child: Icon(Icons.zoom_in),
            tooltip: 'Zoom In',
          ),
          SizedBox(height: 50),
         
        ],
      ),
    );
  }

  Widget _buildToolbarButton(IconData icon, String label, VoidCallback onPressed) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(icon, size: 24),
            onPressed: onPressed,
            tooltip: label,
          ),
          SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

// Grid painter for canvas background
class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey[300]!
      ..strokeWidth = 0.5;

    // Draw vertical lines
    for (double x = 0; x <= size.width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Draw horizontal lines
    for (double y = 0; y <= size.height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Draw thicker lines every 100px
    final thickPaint = Paint()
      ..color = Colors.grey[400]!
      ..strokeWidth = 1.0;

    for (double x = 0; x <= size.width; x += 100) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), thickPaint);
    }

    for (double y = 0; y <= size.height; y += 100) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thickPaint);
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

// Print preview screen with dynamic data
class PrintPreviewScreen extends StatelessWidget {
  final List<LabelElement> elements;
  final double width;
  final double height;
  final Map<String, dynamic> dynamicData;

  const PrintPreviewScreen({
    super.key,
    required this.elements,
    required this.width,
    required this.height,
    required this.dynamicData,
  });

  String _resolveDynamicText(String text, Map<String, dynamic> data) {
    final now = data['date'] ?? DateTime.now();
    final date =
        "${now.day} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][now.month - 1]} ${now.year}";
    
    return text
        .replaceAll('{{date}}', date)
        .replaceAll('{{weight}}', data['weight']?.toString() ?? '2')
        .replaceAll('{{amount}}', data['amount']?.toString() ?? '1500')
        .replaceAll('{{order}}', data['orderNumber']?.toString() ?? '#123')
        .replaceAll('{{customer}}', data['customerName']?.toString() ?? 'Customer')
        .replaceAll('{{address}}', data['address']?.toString() ?? 'Address')
        .replaceAll('{{phone}}', data['phone']?.toString() ?? 'Phone');
  }

  Widget _buildPreviewElement(LabelElement e, Map<String, dynamic> data) {
    return Positioned(
      left: e.x,
      top: e.y,
      child: Container(
        width: e.width,
        height: e.height,
        child: switch (e.type) {
          ElementType.text => Container(
              color: Colors.white,
              child: Center(
                child: Text(
                  _resolveDynamicText(e.content, data),
                  style: TextStyle(fontSize: e.fontSize.toDouble()),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ElementType.qr => Container(
              color: Colors.white,
              child: QrImageView(
                data: _resolveDynamicText(e.content, data),
                size: e.width,
                backgroundColor: Colors.white,
              ),
            ),
          ElementType.barcode => Container(
              color: Colors.white,
              child: BarcodeWidget(
                barcode: Barcode.code128(),
                data: _resolveDynamicText(e.content, data),
                width: e.width,
                height: e.height,
                color: Colors.black,
              ),
            ),
          ElementType.logo => Container(
              color: Colors.white,
              child: Image.network(
                e.content,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Center(child: Icon(Icons.business));
                },
              ),
            ),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Print Preview - E-Bill'),
        backgroundColor: Colors.green,
        actions: [
          IconButton(
            icon: Icon(Icons.print),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Printing...')),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.share),
            onPressed: () {
              // TODO: Implement share logic
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(16),
              color: Colors.grey[100],
              child: Center(
                child: Container(
                  width: width,
                  height: height,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.black, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.5),
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: elements
                        .map((e) => _buildPreviewElement(e, dynamicData))
                        .toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.all(16),
        color: Colors.grey[100],
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton.icon(
              icon: Icon(Icons.arrow_back),
              label: Text('Back to Designer'),
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
            ElevatedButton.icon(
              icon: Icon(Icons.print),
              label: Text('Print Label'),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Printing label...'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}