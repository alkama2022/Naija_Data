import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/phone_validator.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_input.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/data/models/saved_phone.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Management screen for saved phone numbers / beneficiaries.
class SavedPhoneManagementScreen extends StatefulWidget {
  const SavedPhoneManagementScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<SavedPhoneManagementScreen> createState() =>
      _SavedPhoneManagementScreenState();
}

class _SavedPhoneManagementScreenState extends State<SavedPhoneManagementScreen>
    with AppStateListener<SavedPhoneManagementScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  List<SavedPhone> _savedPhones = [];
  final _labelController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSaving = false;
  bool _isLoading = true;
  String? _error;
  SavedPhone? _editingPhone;

  @override
  void initState() {
    super.initState();
    _loadSavedPhones();
  }

  @override
  void dispose() {
    _labelController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPhones() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final phones = await _api.getSavedPhones();
      if (!mounted) return;
      setState(() {
        _savedPhones = phones.map((p) => SavedPhone.fromMap(p)).toList();
        _isLoading = false;
      });
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load saved phone numbers. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _savePhone() async {
    final label = _labelController.text.trim();
    final phone = _phoneController.text.trim();

    if (label.isEmpty) {
      setState(() {
        _error = 'Please enter a name for the phone number.';
      });
      return;
    }

    if (!isValidNigerianPhone(phone)) {
      setState(() {
        _error = 'Please enter a valid Nigerian phone number.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      if (_editingPhone != null) {
        // Update existing phone number
        await _api.deleteSavedPhone(id: _editingPhone!.id);
        await _api.savePhone(
          phone: phone,
          label: label,
        );
        // Refresh the phone from the result if needed
      } else {
        // Save new phone number
        await _api.savePhone(phone: phone, label: label);
      }

      // Reload saved phones
      await _loadSavedPhones();
      if (!mounted) return;
      _labelController.clear();
      _phoneController.clear();
      setState(() {
        _isSaving = false;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Phone number saved successfully.'),
        ),
      );
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = failure.message;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${failure.message}')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Could not save phone number. Please try again.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('An unexpected error occurred.')),
      );
    }
  }

  Future<void> _deletePhone(SavedPhone phone) async {
    final confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete saved number'),
        content: Text(
            'Are you sure you want to remove "${phone.label}" (${phone.formattedPhone})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed ?? false) {
      await _api.deleteSavedPhone(id: phone.id);
      await _loadSavedPhones();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number removed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Phone Numbers'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: kTextMuted),
                      ),
                      const SizedBox(height: 16),
                      AppButton(
                        onPressed: _loadSavedPhones,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _savedPhones.isEmpty
                  ? _buildEmptyState()
                  : _buildPhoneList(),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          setState(() {
            _editingPhone = null;
            _labelController.clear();
            _phoneController.clear();
            _error = null;
          });
          _showPhoneFormDialog();
        },
        tooltip: 'Add Saved Number',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.phone_android_outlined,
            size: 80,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          const Text(
            'No saved phone numbers yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: kTextPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Add phone numbers during purchase or from the management screen',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          AppButton(
            onPressed: () => _showPhoneFormDialog(),
            child: const Text('Add First Number'),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _savedPhones.length,
      itemBuilder: (context, index) {
        final phone = _savedPhones[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).primaryColor,
              child: Text(
                phone.label.isNotEmpty ? phone.label[0] : 'S',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
            title: Text(
              phone.label,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 15,
              ),
            ),
            subtitle: Text(
              phone.formattedPhone,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[700],
                fontFamily: 'monospace',
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  tooltip: 'Edit',
                  onPressed: () {
                    setState(() {
                      _editingPhone = phone;
                      _labelController.text = phone.label;
                      _phoneController.text = phone.phone;
                    });
                    _showPhoneFormDialog();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  tooltip: 'Delete',
                  onPressed: () => _deletePhone(phone),
                ),
              ],
            ),
            onTap: () {
              // Select this phone number - populate the input field
              // This would typically navigate back to the purchase screen
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content:
                      Text('Selected ${phone.label}: ${phone.formattedPhone}'),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showPhoneFormDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          _editingPhone != null ? 'Edit saved number' : 'Add saved number',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppInput(
                controller: _labelController,
                label: 'Contact name',
                hint: 'e.g. Mum, Dad, Office',
              ),
              const SizedBox(height: 12),
              AppInput(
                controller: _phoneController,
                label: 'Phone number',
                hint: '08012345678',
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _isSaving
                ? null
                : () {
                    Navigator.of(context).pop();
                    _savePhone();
                  },
            child: _isSaving
                ? const Text('Saving...')
                : Text(_editingPhone != null ? 'Update' : 'Save'),
          ),
        ],
      ),
    );
  }
}
