import base64
import hashlib
import os

import paramiko


class SSHValidator():

    """
    Class Docstring - SSHValidator

    Validates the host keys of the SSH connections (paramiko and scp) against a known_hosts file.

    ...

    ----------
    Attributes and Variables
    ----------
    HOST_KEY_MISMATCH_MESSAGE
        Message returned when the host key does not match the key registered in known_hosts.

    HOST_KEY_UNKNOWN_MESSAGE
        Message returned when the host is not registered in known_hosts.

    NEW_HOST_KEY_MESSAGE
        Message logged when a new host key is registered in known_hosts.

    ACCEPT_NEW_HOST_KEY_MESSAGE
        Message logged when unknown hosts are allowed to be registered on the first connection.

    self.known_hosts_file
        Path of the known_hosts file used to verify and register host keys.

    self.accept_new_host_key
        If True, unknown hosts are registered on the first connection. Otherwise they are rejected.

    self.logger
        Logger instance.

    ----------
    Methods
    ----------
    get_known_hosts_file
        Returns the known_hosts file used to verify and register host keys.

    configure_host_key_verification
        Loads the known_hosts entries and defines the policy for hosts that are not registered.

    scp_host_key_options
        Builds the OpenSSH options used by scp to verify the host key with the same criteria as paramiko.

    describe_host_key_error
        Identifies if an exception was produced by the host key verification.

    """

    HOST_KEY_MISMATCH_MESSAGE   = "SSH host key verification failed. The host key does not match the key registered in known_hosts, the connection was stopped."

    HOST_KEY_UNKNOWN_MESSAGE    = "SSH host key verification failed. The host is not registered in known_hosts. Add its key to known_hosts or set --ssh-accept-new-host-key to register it on the first connection."

    NEW_HOST_KEY_MESSAGE        = "SSH: New host key registered in known_hosts for {hostname} ({key_type} SHA256:{fingerprint})."

    ACCEPT_NEW_HOST_KEY_MESSAGE = "SSH: Unknown hosts will be registered in known_hosts on the first connection (--ssh-accept-new-host-key)."

    class AcceptNewHostKeyPolicy(paramiko.MissingHostKeyPolicy):
        """
        Class Docstring - AcceptNewHostKeyPolicy

        Equivalent to the OpenSSH StrictHostKeyChecking=accept-new option. Hosts that are not registered
        are accepted and appended to the known_hosts file. A host whose key changed is still rejected by
        paramiko with a BadHostKeyException.

        """

        def __init__(self, validator):

            self.validator              =   validator

        def missing_host_key(self, client, hostname, key):

            client.get_host_keys().add(hostname, key.get_name(), key)

            known_hosts_directory       =   os.path.dirname(self.validator.known_hosts_file)

            if known_hosts_directory:

                os.makedirs(known_hosts_directory, exist_ok=True)

            with open(self.validator.known_hosts_file, "a", encoding="utf-8") as file:

                file.write(f"{hostname} {key.get_name()} {key.get_base64()}\n")

            fingerprint                 =   base64.b64encode(hashlib.sha256(key.asbytes()).digest()).decode("ascii").rstrip("=")

            self.validator.logger.warning(self.validator.NEW_HOST_KEY_MESSAGE.format(hostname=hostname, key_type=key.get_name(), fingerprint=fingerprint))

    def __init__(self, known_hosts_file, accept_new_host_key, logger):

        self.custom_known_hosts_file    =   known_hosts_file

        self.known_hosts_file           =   self.get_known_hosts_file(known_hosts_file)

        self.accept_new_host_key        =   bool(accept_new_host_key)

        self.logger                     =   logger

    def get_known_hosts_file(self, known_hosts_file=None):
        """
        Method Docstring - get_known_hosts_file

        Returns the known_hosts file used to verify and register host keys.

        ...

        ----------
        Parameters
        ----------
        known_hosts_file: str
            Path provided by the user. If not provided, the default OpenSSH file of the user is used.

        ----------
        Returns
        ----------
        str
            Path of the known_hosts file.

        """

        return os.path.expanduser(known_hosts_file) if known_hosts_file else os.path.expanduser(os.path.join("~", ".ssh", "known_hosts"))

    def configure_host_key_verification(self, ssh_client):
        """
        Method Docstring - configure_host_key_verification

        Loads the known_hosts entries and defines the policy for hosts that are not registered.

        ...

        ----------
        Parameters
        ----------
        ssh_client: paramiko.SSHClient
            Client to configure.

        """

        ssh_client.load_system_host_keys()

        if os.path.exists(self.known_hosts_file):

            ssh_client.load_system_host_keys(self.known_hosts_file)

        if self.accept_new_host_key:

            self.logger.warning(self.ACCEPT_NEW_HOST_KEY_MESSAGE)

            ssh_client.set_missing_host_key_policy(self.AcceptNewHostKeyPolicy(self))

        else:

            ssh_client.set_missing_host_key_policy(paramiko.RejectPolicy())

    def scp_host_key_options(self):
        """
        Method Docstring - scp_host_key_options

        Builds the OpenSSH options used by scp to verify the host key with the same criteria as paramiko.

        ...

        ----------
        Returns
        ----------
        list
            Options to include in the scp command.

        """

        options = ["-o", f"StrictHostKeyChecking={'accept-new' if self.accept_new_host_key else 'yes'}"]

        if self.custom_known_hosts_file:

            options.extend(["-o", f'UserKnownHostsFile="{self.known_hosts_file.replace(os.sep, "/")}"'])

        return options

    def describe_host_key_error(self, error):
        """
        Method Docstring - describe_host_key_error

        Identifies if an exception was produced by the host key verification.

        ...

        ----------
        Parameters
        ----------
        error: Exception
            Exception raised during the SSH connection.

        ----------
        Returns
        ----------
        str | None
            Message for the user if the error is related to the host key verification, None otherwise.

        """

        if isinstance(error, paramiko.BadHostKeyException):

            return self.HOST_KEY_MISMATCH_MESSAGE

        if isinstance(error, paramiko.SSHException) and "not found in known_hosts" in str(error):

            return self.HOST_KEY_UNKNOWN_MESSAGE

        return None
